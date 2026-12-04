const { createHash } = require('node:crypto');
const asyncHandler = require('express-async-handler');
const { query, getOne, pool } = require('../config/db');
const config = require('../config/env');
const { notify } = require('../services/notificationService');
const { writeAuditLog } = require('../utils/auditLog');
const {
  addPlanDuration,
  normalizeBillingMode,
  resolveSubscriptionEnd,
  describePlanUsage,
  getEventQuotaState,
} = require('../services/planEntitlements');
const { getSchemaCapabilities } = require('../services/schemaCapabilities');

/**
 * Potongan SQL untuk mengulang kuota event pada periode langganan baru.
 * Kosong bila kolom `subscriptions.events_used` belum ada (migration belum
 * diterapkan) agar query tidak gagal.
 */
const eventsUsedResetSql = async () => {
  const capabilities = await getSchemaCapabilities();
  return capabilities.subscriptionEventsUsed ? ', events_used = 0' : '';
};

const BILLING_INTERVALS = new Set(['MONTHLY', 'YEARLY']);

const deriveVirtualAccountNumber = (payment) => {
  const seed = String(payment?.payment_reference || payment?.invoice_number || payment?.id || '0');
  const hex = createHash('sha256').update(seed).digest('hex');
  const digits = BigInt(`0x${hex.slice(0, 14)}`).toString().padStart(14, '0').slice(0, 14);
  return `88${digits}`;
};

const formatPaymentMethodLabel = (method) => {
  const normalized = String(method || '').trim().toUpperCase();
  if (!normalized || normalized === 'SIMULATED_VIRTUAL_ACCOUNT') {
    return 'Virtual Account (Simulasi)';
  }
  if (normalized === 'FREE') {
    return 'Gratis (Aktivasi Langsung)';
  }
  return String(method).trim();
};

const serializeSubscriptionPayment = (payment, extra = {}) => ({
  id: payment.id,
  subscription_id: payment.subscription_id,
  invoice_number: payment.invoice_number,
  amount: Number(payment.amount),
  method: 'virtual_account',
  payment_method: formatPaymentMethodLabel(payment.method),
  status: String(payment.status).toLowerCase(),
  payment_reference: payment.payment_reference,
  virtual_account_number: deriveVirtualAccountNumber(payment),
  va_bank: 'Simulasi Virtual Account',
  paid_at: payment.paid_at,
  expires_at: payment.expires_at,
  created_at: payment.created_at,
  ...(extra.planName || payment.plan_name
    ? { plan_name: extra.planName || payment.plan_name }
    : {}),
  ...(extra.subscriptionStatus || payment.subscription_status
    ? { subscription_status: String(extra.subscriptionStatus || payment.subscription_status).toLowerCase() }
    : {}),
});

const priceFor = (plan, interval = 'MONTHLY') => {
  if (plan.is_free) return 0;
  if (plan.price !== null && plan.price !== undefined) {
    return Number(plan.price) || 0;
  }
  return Number(interval === 'YEARLY' ? plan.price_yearly : plan.price_monthly) || 0;
};

const loadPlanWithFeatures = async (planId) => {
  const plan = await getOne('SELECT * FROM plans WHERE id = $1', [planId]);
  if (!plan) return null;
  const features = await query('SELECT key, value FROM plan_features WHERE plan_id = $1', [planId]);
  return {
    id: plan.id,
    name: plan.name,
    description: plan.description,
    status: String(plan.status).toLowerCase(),
    is_free: plan.is_free,
    price: Number(plan.price ?? (plan.is_free ? 0 : plan.price_monthly ?? plan.price_yearly ?? 0)),
    billing_mode: normalizeBillingMode(plan.billing_mode).toLowerCase(),
    duration_value: Number(plan.duration_value) || 1,
    duration_unit: String(plan.duration_unit || 'MONTH').toLowerCase(),
    events_quota: plan.events_quota == null ? null : Number(plan.events_quota),
    price_monthly: plan.price_monthly === null ? null : Number(plan.price_monthly),
    price_yearly: plan.price_yearly === null ? null : Number(plan.price_yearly),
    max_active_events: plan.max_active_events,
    max_tickets_per_event: plan.max_tickets_per_event,
    max_staff_per_event: plan.max_staff_per_event,
    features: Object.fromEntries(features.map((f) => [f.key, f.value])),
  };
};

/**
 * Status langganan yang ditampilkan ke klien. Paket berbasis durasi yang sudah
 * melewati `ends_at` dilaporkan `expired` tanpa mengubah baris database, karena
 * status tersimpan tetap menjadi sumber audit. Paket berbasis kuota tidak
 * kedaluwarsa karena waktu: batasnya adalah jumlah event.
 */
const resolveSubscriptionStatus = (row, plan) => {
  const status = String(row?.status || '').toLowerCase();
  if (status !== 'active') return status;
  if (normalizeBillingMode(plan?.billing_mode) === 'EVENT_QUOTA') return status;
  const endsAt = row?.ends_at ? new Date(row.ends_at).getTime() : NaN;
  if (Number.isFinite(endsAt) && endsAt <= Date.now()) return 'expired';
  return status;
};

const toSubscriptionDto = (row, plan, payment, pendingPayment = null) => ({
  id: row.id,
  organizer_id: row.organizer_id,
  plan_id: row.plan_id,
  status: resolveSubscriptionStatus(row, plan),
  billing_interval: row.billing_interval ? row.billing_interval.toLowerCase() : null,
  duration_value: plan?.duration_value ?? 1,
  duration_unit: plan?.duration_unit ?? 'month',
  ...describePlanUsage(plan, row.events_used),
  starts_at: row.starts_at,
  ends_at: row.ends_at,
  auto_renew: row.auto_renew,
  plan,
  latest_payment: payment ? serializeSubscriptionPayment(payment, { planName: plan?.name }) : null,
  pending_payment: pendingPayment
    ? serializeSubscriptionPayment(pendingPayment, { planName: pendingPayment.plan_name || plan?.name })
    : null,
});

const getCurrentSubscription = async (organizerId) => {
  const activeRow = await getOne(
    `SELECT * FROM subscriptions
     WHERE organizer_id = $1 AND status = 'ACTIVE'
     ORDER BY created_at DESC LIMIT 1`,
    [organizerId]
  );
  const pendingRow = await getOne(
    `SELECT s.*, pl.name AS pending_plan_name
     FROM subscriptions s
     LEFT JOIN plans pl ON pl.id = s.plan_id
     WHERE s.organizer_id = $1 AND s.status = 'PENDING_PAYMENT'
     ORDER BY s.updated_at DESC, s.created_at DESC LIMIT 1`,
    [organizerId]
  );

  const row = activeRow || pendingRow;
  if (!row) return null;
  const plan = await loadPlanWithFeatures(row.plan_id);
  const payment = await getOne(
    'SELECT * FROM subscription_payments WHERE subscription_id = $1 ORDER BY created_at DESC LIMIT 1',
    [row.id]
  );

  let pendingPayment = null;
  if (pendingRow) {
    const latestPendingInvoice = await getOne(
      `SELECT * FROM subscription_payments
       WHERE subscription_id = $1 AND status IN ('PENDING', 'FAILED')
       ORDER BY created_at DESC LIMIT 1`,
      [pendingRow.id]
    );
    if (latestPendingInvoice) {
      pendingPayment = {
        ...latestPendingInvoice,
        plan_name: pendingRow.pending_plan_name || plan?.name,
      };
    }
  }

  return { row, plan, payment, pendingPayment };
};


const getMySubscription = asyncHandler(async (req, res) => {
  const current = await getCurrentSubscription(req.user.id);
  if (!current) {
    // Tanpa langganan aktif: tampilkan pemakaian tier gratis (100 event) agar
    // Organizer tetap dapat memantau sisa kuota pembuatan event.
    const usage = await getEventQuotaState(req.user.id);
    return res.json({ success: true, subscription: null, usage });
  }
  const subscription = toSubscriptionDto(
    current.row,
    current.plan,
    current.payment,
    current.pendingPayment
  );
  // Paket gratis sebelum migration: `events_used` belum ada, sehingga pemakaian
  // dihitung dari jumlah event agar angka kuota yang tampil tidak menyesatkan.
  if (current.plan?.is_free === true) {
    const capabilities = await getSchemaCapabilities();
    if (!capabilities.subscriptionEventsUsed) {
      const usage = await getEventQuotaState(req.user.id);
      Object.assign(subscription, {
        billing_mode: usage.billing_mode,
        events_quota: usage.events_quota,
        events_used: usage.events_used,
        events_remaining: usage.events_remaining,
        time_unlimited: usage.time_unlimited,
      });
    }
  }
  res.json({
    success: true,
    subscription,
  });
});


/**
 * POST /api/subscriptions
 * Berlangganan atau mengganti paket. Paket gratis langsung aktif; paket berbayar
 * membuat invoice PENDING_PAYMENT beserta VA simulasi tanpa mematikan paket aktif lama.
 */
const subscribe = asyncHandler(async (req, res) => {
  const { planId } = req.body;
  const interval = String(req.body.billingInterval || 'MONTHLY').toUpperCase();
  if (!planId) {
    res.status(400);
    throw new Error('planId wajib diisi');
  }
  if (!BILLING_INTERVALS.has(interval)) {
    res.status(400);
    throw new Error('billingInterval harus MONTHLY atau YEARLY');
  }

  const plan = await getOne('SELECT * FROM plans WHERE id = $1', [planId]);
  if (!plan) {
    res.status(404);
    throw new Error('Paket tidak ditemukan');
  }
  if (String(plan.status) !== 'ACTIVE') {
    res.status(409);
    throw new Error('Paket tidak aktif');
  }

  const amount = priceFor(plan, interval);
  if (!plan.is_free && amount <= 0) {
    res.status(409);
    throw new Error('Harga paket belum ditetapkan');
  }

  const now = new Date();
  const billingMode = normalizeBillingMode(plan.billing_mode);
  const isQuotaPlan = billingMode === 'EVENT_QUOTA';
  const durationValue = Number(plan.duration_value) || 1;
  const durationUnit = String(plan.duration_unit || (interval === 'YEARLY' ? 'YEAR' : 'MONTH')).toUpperCase();
  // Paket berbasis kuota tidak memakai masa aktif: `ends_at` diisi horizon jauh
  // agar paket tidak pernah "habis" sebelum kuotanya terpakai.
  const endsAt = resolveSubscriptionEnd(now, plan, interval);
  const billingInterval = isQuotaPlan
    ? null
    : durationUnit === 'MONTH' && durationValue === 1
      ? 'MONTHLY'
      : durationUnit === 'YEAR' && durationValue === 1
        ? 'YEARLY'
        : null;
  const subscriptionStatus = amount === 0 ? 'ACTIVE' : 'PENDING_PAYMENT';
  const resetEventsUsedSql = await eventsUsedResetSql();
  const client = await pool.connect();
  let subscriptionId;
  let paymentRow;
  try {
    await client.query('BEGIN');

    const activeSubResult = await client.query(
      `SELECT * FROM subscriptions
       WHERE organizer_id = $1 AND status = 'ACTIVE'
       ORDER BY created_at DESC LIMIT 1
       FOR UPDATE`,
      [req.user.id]
    );
    const activeSub = activeSubResult.rows[0] || null;
    if (activeSub && activeSub.plan_id === plan.id) {
      res.status(409);
      throw new Error('Anda sudah berlangganan paket ini');
    }

    const pendingSubResult = await client.query(
      `SELECT * FROM subscriptions
       WHERE organizer_id = $1 AND status = 'PENDING_PAYMENT'
       ORDER BY updated_at DESC, created_at DESC LIMIT 1
       FOR UPDATE`,
      [req.user.id]
    );
    const pendingSub = pendingSubResult.rows[0] || null;

    if (pendingSub) {
      await client.query(
        `UPDATE subscription_payments
         SET status = 'CANCELLED'
         WHERE subscription_id = $1 AND status IN ('PENDING', 'FAILED')`,
        [pendingSub.id]
      );
    }

    if (amount === 0) {
      if (pendingSub) {
        await client.query(
          "UPDATE subscriptions SET status = 'CANCELLED', auto_renew = false, updated_at = NOW() WHERE id = $1",
          [pendingSub.id]
        );
      }
      if (activeSub) {
        const updated = await client.query(
          `UPDATE subscriptions
           SET plan_id = $1, status = 'ACTIVE', billing_interval = $2,
               starts_at = $3, ends_at = $4${resetEventsUsedSql}, updated_at = NOW()
           WHERE id = $5
           RETURNING id`,
          [plan.id, billingInterval, now.toISOString(), endsAt.toISOString(), activeSub.id]
        );
        subscriptionId = updated.rows[0].id;
        await client.query(
          `INSERT INTO subscription_history
             (id, subscription_id, from_plan_id, to_plan_id, changed_by_id, reason, created_at)
           VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, NOW())`,
          [subscriptionId, activeSub.plan_id, plan.id, req.user.id, `Ganti paket ke ${plan.name} (${durationValue} ${durationUnit.toLowerCase()})`]
        );
      } else {
        const inserted = await client.query(
          `INSERT INTO subscriptions
             (id, organizer_id, plan_id, status, billing_interval, starts_at, ends_at, auto_renew, created_at, updated_at)
           VALUES (gen_random_uuid(), $1, $2, 'ACTIVE', $3, $4, $5, false, NOW(), NOW())
           RETURNING id`,
          [req.user.id, plan.id, billingInterval, now.toISOString(), endsAt.toISOString()]
        );
        subscriptionId = inserted.rows[0].id;
        await client.query(
          `INSERT INTO subscription_history
             (id, subscription_id, to_plan_id, changed_by_id, reason, created_at)
           VALUES (gen_random_uuid(), $1, $2, $3, $4, NOW())`,
          [subscriptionId, plan.id, req.user.id, `Langganan baru ${plan.name} (${durationValue} ${durationUnit.toLowerCase()})`]
        );
      }
    } else if (pendingSub) {
      const updated = await client.query(
        `UPDATE subscriptions
         SET plan_id = $1, status = 'PENDING_PAYMENT', billing_interval = $2,
             starts_at = $3, ends_at = $4, updated_at = NOW()
         WHERE id = $5
         RETURNING id`,
        [plan.id, billingInterval, now.toISOString(), endsAt.toISOString(), pendingSub.id]
      );
      subscriptionId = updated.rows[0].id;
      await client.query(
        `INSERT INTO subscription_history
           (id, subscription_id, from_plan_id, to_plan_id, changed_by_id, reason, created_at)
         VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, NOW())`,
        [subscriptionId, pendingSub.plan_id, plan.id, req.user.id, `Checkout paket ${plan.name} (${durationValue} ${durationUnit.toLowerCase()})`]
      );
    } else {
      const inserted = await client.query(
        `INSERT INTO subscriptions
           (id, organizer_id, plan_id, status, billing_interval, starts_at, ends_at, auto_renew, created_at, updated_at)
         VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, $6, false, NOW(), NOW())
         RETURNING id`,
        [req.user.id, plan.id, subscriptionStatus, billingInterval, now.toISOString(), endsAt.toISOString()]
      );
      subscriptionId = inserted.rows[0].id;
      await client.query(
        `INSERT INTO subscription_history
           (id, subscription_id, from_plan_id, to_plan_id, changed_by_id, reason, created_at)
         VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, NOW())`,
        [subscriptionId, activeSub ? activeSub.plan_id : null, plan.id, req.user.id, `Checkout paket ${plan.name} (${durationValue} ${durationUnit.toLowerCase()})`]
      );
    }

    const invoiceNumber = `INV-SUB-${now.getTime()}-${String(Math.floor(Math.random() * 1e4)).padStart(4, '0')}`;
    const paymentExpiresAt = amount === 0
      ? null
      : new Date(now.getTime() + 24 * 60 * 60 * 1000).toISOString();
    const payment = await client.query(
      `INSERT INTO subscription_payments
         (id, subscription_id, invoice_number, amount, method, status, payment_reference, paid_at, expires_at, created_at)
       VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, $6, $7, $8, NOW())
       RETURNING *`,
      [
        subscriptionId,
        invoiceNumber,
        amount,
        'SIMULATED_VIRTUAL_ACCOUNT',
        amount === 0 ? 'PAID' : 'PENDING',
        `SUB-${invoiceNumber}`,
        amount === 0 ? now.toISOString() : null,
        paymentExpiresAt,
      ]
    );
    paymentRow = payment.rows[0];

    if (amount === 0) {
      await client.query(
        `INSERT INTO platform_transactions
           (id, subscription_payment_id, gross_amount, commission_rate, commission_amount,
            service_fee, platform_revenue, organizer_net_amount, created_at)
         VALUES (gen_random_uuid(), $1, 0, 0, 0, 0, 0, 0, NOW())
         ON CONFLICT (subscription_payment_id) DO NOTHING`,
        [paymentRow.id]
      );
    }
    await client.query('COMMIT');
  } catch (error) {
    try { await client.query('ROLLBACK'); } catch (_) { /* sudah berakhir */ }
    throw error;
  } finally {
    client.release();
  }

  await notify({
    userId: req.user.id,
    category: 'SUBSCRIPTION',
    title: amount === 0 ? 'Langganan aktif' : 'Invoice langganan dibuat',
    body: amount === 0
      ? `Paket ${plan.name} sudah aktif.`
      : `Invoice paket ${plan.name} sebesar ${amount} menunggu pembayaran.`,
    targetUrl: '/organizer/subscription',
    metadata: { subscriptionId, paymentId: paymentRow.id },
    dedupeKey: `subscription:${subscriptionId}:${paymentRow.id}`,
  });
  const refreshed = await getCurrentSubscription(req.user.id);
  const serializedPayment = serializeSubscriptionPayment(paymentRow, {
    planName: plan.name,
    subscriptionStatus,
  });
  res.status(201).json({
    success: true,
    subscription: refreshed
      ? toSubscriptionDto(
        refreshed.row,
        refreshed.plan,
        refreshed.payment,
        refreshed.pendingPayment
      )
      : null,
    payment: serializedPayment,
    payment_status: amount === 0 ? 'paid' : 'pending_payment',
  });
});


const cancelSubscription = asyncHandler(async (req, res) => {
  const current = await getCurrentSubscription(req.user.id);
  if (!current) {
    res.status(404);
    throw new Error('Tidak ada langganan aktif');
  }
  await query(
    "UPDATE subscriptions SET status = 'CANCELLED', auto_renew = false, updated_at = NOW() WHERE id = $1",
    [current.row.id]
  );
  await query(
    "UPDATE subscription_payments SET status = 'CANCELLED' WHERE subscription_id = $1 AND status IN ('PENDING', 'FAILED')",
    [current.row.id]
  );
  await query(
    `INSERT INTO subscription_history
       (id, subscription_id, from_plan_id, changed_by_id, reason, created_at)
     VALUES (gen_random_uuid(), $1, $2, $3, $4, NOW())`,
    [current.row.id, current.row.plan_id, req.user.id, 'Langganan dibatalkan oleh organizer']
  );
  await notify({
    userId: req.user.id,
    category: 'SUBSCRIPTION',
    title: 'Langganan dibatalkan',
    body: 'Langganan Anda telah dibatalkan.',
    targetUrl: '/organizer/subscription',
    metadata: { subscriptionId: current.row.id },
    dedupeKey: `subscription-cancel:${current.row.id}`,
  });
  res.json({ success: true, message: 'Langganan dibatalkan' });
});

const listMyPayments = asyncHandler(async (req, res) => {
  const rows = await query(
    `SELECT sp.*, pl.name AS plan_name, s.status AS subscription_status
     FROM subscription_payments sp
     JOIN subscriptions s ON s.id = sp.subscription_id
     LEFT JOIN plans pl ON pl.id = s.plan_id
     WHERE s.organizer_id = $1
     ORDER BY sp.created_at DESC LIMIT 50`,
    [req.user.id]
  );
  res.json({
    success: true,
    count: rows.length,
    payments: rows.map((row) => serializeSubscriptionPayment(row)),
  });
});

/**
 * GET /api/subscriptions/payments/:id
 * Mengambil detail satu invoice pembayaran langganan milik Organizer.
 */
const getMySubscriptionPayment = asyncHandler(async (req, res) => {
  const row = await getOne(
    `SELECT sp.*, s.organizer_id, s.status AS subscription_status, pl.name AS plan_name
     FROM subscription_payments sp
     JOIN subscriptions s ON s.id = sp.subscription_id
     LEFT JOIN plans pl ON pl.id = s.plan_id
     WHERE sp.id = $1`,
    [req.params.id]
  );
  if (!row) {
    res.status(404);
    throw new Error('Invoice pembayaran langganan tidak ditemukan');
  }
  if (row.organizer_id !== req.user.id) {
    res.status(403);
    throw new Error('Anda tidak memiliki akses ke pembayaran langganan ini');
  }

  res.json({
    success: true,
    payment: serializeSubscriptionPayment(row),
  });
});

/**
 * POST /api/subscriptions/payments/simulate
 * Simulasi pembayaran Virtual Account untuk mengaktifkan paket langganan berbayar.
 */
const simulateMySubscriptionPayment = asyncHandler(async (req, res) => {
  if (config.nodeEnv === 'production' && !config.simulatedPaymentsEnabled) {
    res.status(404);
    throw new Error('Simulated payments are disabled');
  }

  const paymentId = req.body?.payment_id || req.body?.subscription_payment_id;
  const simulateSuccess = req.body?.simulate_success;
  if (!paymentId || typeof simulateSuccess !== 'boolean') {
    res.status(400);
    throw new Error('ID pembayaran langganan dan status simulasi boolean wajib diisi');
  }

  const capabilities = await getSchemaCapabilities();
  const planModeColumns = capabilities.eventQuota
    ? 'pl.billing_mode, pl.events_quota,'
    : "'DURATION' AS billing_mode, NULL::integer AS events_quota,";
  const resetEventsUsedSql = await eventsUsedResetSql();
  const client = await pool.connect();
  let paymentRow;
  let planName = 'Paket Langganan';
  let subscriptionId;
  try {
    await client.query('BEGIN');
    const existingRes = await client.query(
      `SELECT sp.*, s.organizer_id, s.plan_id, s.billing_interval,
              s.starts_at AS subscription_starts_at, s.ends_at AS subscription_ends_at,
              s.status AS subscription_status, pl.name AS plan_name,
              ${planModeColumns} pl.is_free,
              pl.duration_value, pl.duration_unit
       FROM subscription_payments sp
       JOIN subscriptions s ON s.id = sp.subscription_id
       LEFT JOIN plans pl ON pl.id = s.plan_id
       WHERE sp.id = $1
       FOR UPDATE OF sp, s`,
      [paymentId]
    );
    const current = existingRes.rows[0];
    if (!current) {
      res.status(404);
      throw new Error('Invoice pembayaran langganan tidak ditemukan');
    }
    if (current.organizer_id !== req.user.id) {
      res.status(403);
      throw new Error('Anda tidak memiliki akses ke pembayaran langganan ini');
    }

    const currentStatus = String(current.status).toUpperCase();
    if (currentStatus === 'PAID') {
      res.status(400);
      throw new Error('Invoice langganan sudah dibayar');
    }
    if (currentStatus === 'CANCELLED') {
      res.status(400);
      throw new Error('Invoice langganan sudah dibatalkan');
    }
    if (currentStatus === 'EXPIRED' || (current.expires_at && new Date(current.expires_at) < new Date())) {
      res.status(400);
      throw new Error('Invoice langganan sudah kedaluwarsa');
    }
    const parentSubscriptionStatus = String(current.subscription_status || '').toUpperCase();
    if (parentSubscriptionStatus === 'CANCELLED' || parentSubscriptionStatus === 'SUSPENDED') {
      res.status(409);
      throw new Error('Langganan sudah dibatalkan atau ditangguhkan');
    }

    planName = current.plan_name || 'Paket Langganan';
    subscriptionId = current.subscription_id;
    const now = new Date();

    if (simulateSuccess) {
      const updatedPay = await client.query(
        `UPDATE subscription_payments
         SET status = 'PAID', paid_at = $1
         WHERE id = $2
         RETURNING *`,
        [now.toISOString(), current.id]
      );
      paymentRow = updatedPay.rows[0];

      // Paket berbasis kuota memakai horizon jauh (bukan masa aktif) dan
      // mengulang kuota event dari nol pada periode langganan baru.
      const endsAt = resolveSubscriptionEnd(now, current, current.billing_interval || 'MONTHLY');
      await client.query(
        `UPDATE subscriptions
         SET status = 'CANCELLED', auto_renew = false, updated_at = NOW()
         WHERE organizer_id = $1 AND id <> $2 AND status = 'ACTIVE'`,
        [req.user.id, subscriptionId]
      );
      await client.query(
        `UPDATE subscriptions
         SET status = 'ACTIVE', starts_at = $1, ends_at = $2${resetEventsUsedSql}, updated_at = NOW()
         WHERE id = $3`,
        [now.toISOString(), endsAt.toISOString(), subscriptionId]
      );
      await client.query(
        `INSERT INTO subscription_history
           (id, subscription_id, from_plan_id, to_plan_id, changed_by_id, reason, created_at)
         VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, NOW())`,
        [
          subscriptionId,
          current.plan_id,
          current.plan_id,
          req.user.id,
          `Pembayaran paket ${planName} selesai (${current.invoice_number})`,
        ]
      );

      const amount = Number(paymentRow.amount) || 0;
      await client.query(
        `INSERT INTO platform_transactions
           (id, subscription_payment_id, gross_amount, commission_rate, commission_amount,
            service_fee, platform_revenue, organizer_net_amount, created_at)
         VALUES (gen_random_uuid(), $1, $2, 0, 0, 0, $2, 0, NOW())
         ON CONFLICT (subscription_payment_id) DO NOTHING`,
        [paymentRow.id, amount]
      );
    } else {
      const updatedPay = await client.query(
        `UPDATE subscription_payments
         SET status = 'FAILED'
         WHERE id = $1
         RETURNING *`,
        [current.id]
      );
      paymentRow = updatedPay.rows[0];
      await client.query(
        `INSERT INTO subscription_history
           (id, subscription_id, from_plan_id, to_plan_id, changed_by_id, reason, created_at)
         VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, NOW())`,
        [
          subscriptionId,
          current.plan_id,
          current.plan_id,
          req.user.id,
          `Simulasi pembayaran paket ${planName} gagal (${current.invoice_number})`,
        ]
      );
    }

    await client.query('COMMIT');
  } catch (error) {
    try { await client.query('ROLLBACK'); } catch (_) { /* transaksi sudah berakhir */ }
    throw error;
  } finally {
    client.release();
  }

  await notify({
    userId: req.user.id,
    category: 'SUBSCRIPTION',
    title: simulateSuccess ? 'Pembayaran paket berhasil' : 'Pembayaran paket gagal',
    body: simulateSuccess
      ? `Pembayaran untuk paket ${planName} berhasil. Langganan Anda kini aktif.`
      : `Simulasi pembayaran untuk paket ${planName} gagal. Anda dapat mencoba kembali.`,
    targetUrl: '/organizer/subscription',
    metadata: { subscriptionId, paymentId: paymentRow.id },
    dedupeKey: `subscription-pay:${paymentRow.id}:${simulateSuccess ? 'paid' : 'failed'}`,
  });

  const refreshed = await getCurrentSubscription(req.user.id);
  res.json({
    success: true,
    payment: serializeSubscriptionPayment(paymentRow, {
      planName,
      subscriptionStatus: simulateSuccess ? 'active' : 'pending_payment',
    }),
    subscription: refreshed
      ? toSubscriptionDto(
        refreshed.row,
        refreshed.plan,
        refreshed.payment,
        refreshed.pendingPayment
      )
      : null,
  });
});

const listAdminSubscriptions = asyncHandler(async (req, res) => {
  const { status, plan_id, search, limit = 50, offset = 0 } = req.query;
  const whereClauses = [];
  const params = [];

  if (status && status !== 'all') {
    params.push(status.toUpperCase());
    whereClauses.push(`s.status = $${params.length}`);
  }
  if (plan_id) {
    params.push(plan_id);
    whereClauses.push(`s.plan_id = $${params.length}`);
  }
  if (search && search.trim()) {
    params.push(`%${search.trim().toLowerCase()}%`);
    whereClauses.push(`(LOWER(p.name) LIKE $${params.length} OR LOWER(p.email) LIKE $${params.length})`);
  }

  const whereStr = whereClauses.length > 0 ? `WHERE ${whereClauses.join(' AND ')}` : '';
  const pageLimit = Math.min(Number(limit) || 50, 100);
  const pageOffset = Number(offset) || 0;

  const capabilities = await getSchemaCapabilities();
  const planModeColumns = capabilities.eventQuota
    ? 'pl.billing_mode, pl.events_quota, pl.is_free,'
    : "'DURATION' AS billing_mode, NULL::integer AS events_quota, pl.is_free,";
  const subscriptionUsageColumns = capabilities.subscriptionEventsUsed
    ? 's.events_used,'
    : '0 AS events_used,';
  const rows = await query(
    `SELECT s.*, p.name AS organizer_name, p.email AS organizer_email,
            pl.name AS plan_name, pl.price_monthly, pl.price_yearly,
            pl.price, pl.duration_value, pl.duration_unit,
            ${planModeColumns}
            ${subscriptionUsageColumns}
            lp.amount AS last_payment_amount,
            COALESCE(lp.paid_at, lp.created_at) AS last_payment_date
     FROM subscriptions s
     LEFT JOIN profiles p ON p.id = s.organizer_id
     LEFT JOIN plans pl ON pl.id = s.plan_id
     LEFT JOIN LATERAL (
       SELECT sp.amount, sp.paid_at, sp.created_at
       FROM subscription_payments sp
       WHERE sp.subscription_id = s.id
       ORDER BY COALESCE(sp.paid_at, sp.created_at) DESC, sp.created_at DESC
       LIMIT 1
     ) lp ON true
     ${whereStr}
     ORDER BY s.created_at DESC
     LIMIT $${params.length + 1} OFFSET $${params.length + 2}`,
    [...params, pageLimit, pageOffset]
  );

  const countRow = await getOne(
    `SELECT COUNT(*)::bigint AS total
     FROM subscriptions s
     LEFT JOIN profiles p ON p.id = s.organizer_id
     ${whereStr}`,
    params
  );

  const subscriptionIds = rows.map((r) => r.id).filter(Boolean);
  const historyBySub = new Map();
  const paymentsBySub = new Map();

  if (subscriptionIds.length > 0) {
    const [historyRows, paymentRows] = await Promise.all([
      query(
        `SELECT sh.id, sh.subscription_id, sh.reason, sh.created_at,
                fp.name AS from_plan_name, tp.name AS to_plan_name
         FROM subscription_history sh
         LEFT JOIN plans fp ON fp.id = sh.from_plan_id
         LEFT JOIN plans tp ON tp.id = sh.to_plan_id
         WHERE sh.subscription_id = ANY($1::uuid[])
         ORDER BY sh.created_at DESC`,
        [subscriptionIds]
      ),
      query(
        `SELECT sp.id, sp.subscription_id, sp.invoice_number, sp.amount,
                sp.method, sp.status, sp.paid_at, sp.expires_at, sp.created_at
         FROM subscription_payments sp
         WHERE sp.subscription_id = ANY($1::uuid[])
         ORDER BY COALESCE(sp.paid_at, sp.created_at) DESC, sp.created_at DESC`,
        [subscriptionIds]
      ),
    ]);

    for (const h of historyRows) {
      const list = historyBySub.get(h.subscription_id) || [];
      list.push(h);
      historyBySub.set(h.subscription_id, list);
    }
    for (const p of paymentRows) {
      const list = paymentsBySub.get(p.subscription_id) || [];
      list.push(p);
      paymentsBySub.set(p.subscription_id, list);
    }
  }

  res.json({
    success: true,
    count: rows.length,
    total: Number(countRow?.total) || rows.length,
    subscriptions: rows.map((r) => ({
      id: r.id,
      organizer_id: r.organizer_id,
      organizer_name: r.organizer_name || '-',
      organizer_email: r.organizer_email || '-',
      plan_id: r.plan_id,
      plan_name: r.plan_name || '-',
      price: r.price != null ? Number(r.price) : null,
      duration_value: Number(r.duration_value) || 1,
      duration_unit: String(r.duration_unit || 'MONTH').toLowerCase(),
      ...describePlanUsage(r, r.events_used),
      status: resolveSubscriptionStatus(r, r),
      billing_interval: r.billing_interval ? r.billing_interval.toLowerCase() : null,
      starts_at: r.starts_at,
      ends_at: r.ends_at,
      auto_renew: r.auto_renew,
      last_payment_amount: r.last_payment_amount != null ? Number(r.last_payment_amount) : 0,
      last_payment_date: r.last_payment_date || r.starts_at || r.created_at,
      created_at: r.created_at,
      change_history: (historyBySub.get(r.id) || []).map((h) => ({
        id: h.id,
        from_plan: h.from_plan_name || 'Paket Awal',
        to_plan: h.to_plan_name || (h.from_plan_name ? 'Dihentikan' : (r.plan_name || '-')),
        changed_at: h.created_at,
        reason: h.reason || '-',
      })),
      payment_history: (paymentsBySub.get(r.id) || []).map((p) => ({
        id: p.id,
        invoice_number: p.invoice_number,
        amount: Number(p.amount) || 0,
        payment_method: formatPaymentMethodLabel(p.method),
        status: String(p.status || 'PENDING').toUpperCase(),
        paid_at: p.paid_at || p.created_at,
        created_at: p.created_at,
        expires_at: p.expires_at,
      })),
    })),
  });
});

const serializeAdminSubscriptionMutation = (row) => ({
  id: row.id,
  organizer_id: row.organizer_id,
  plan_id: row.plan_id,
  status: String(row.status).toLowerCase(),
  billing_interval: row.billing_interval ? row.billing_interval.toLowerCase() : null,
  starts_at: row.starts_at,
  ends_at: row.ends_at,
  auto_renew: row.auto_renew,
  updated_at: row.updated_at,
});

const ADMIN_MUTABLE_SUBSCRIPTION_STATUSES = new Set(['ACTIVE', 'SUSPENDED']);
const MAX_EXTENSION_DAYS = 3650;

const runSubscriptionAdminMutation = async (subscriptionId, actorId, mutateFn) => {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const existingResult = await client.query(
      'SELECT * FROM subscriptions WHERE id = $1 FOR UPDATE',
      [subscriptionId]
    );
    const current = existingResult.rows[0];
    if (!current) {
      const err = new Error('Langganan tidak ditemukan');
      err.statusCode = 404;
      throw err;
    }

    const { sql, params, historyReason, meta } = mutateFn(current);
    const updateResult = await client.query(sql, params);
    const updated = updateResult.rows[0];

    await client.query(
      `INSERT INTO subscription_history
         (id, subscription_id, from_plan_id, to_plan_id, changed_by_id, reason, created_at)
       VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, NOW())`,
      [updated.id, updated.plan_id, updated.plan_id, actorId, historyReason]
    );
    await client.query('COMMIT');
    return { current, updated, meta };
  } catch (error) {
    try { await client.query('ROLLBACK'); } catch (_) { /* transaksi sudah berakhir */ }
    throw error;
  } finally {
    client.release();
  }
};

/**
 * PUT /api/admin/subscriptions/:id/status
 * Menangguhkan (SUSPENDED) atau mengaktifkan kembali (ACTIVE) langganan Organizer.
 */
const updateAdminSubscriptionStatus = asyncHandler(async (req, res) => {
  const { id } = req.params;
  const requestedStatus = String(req.body?.status || '').trim().toUpperCase();
  const reason = typeof req.body?.reason === 'string' ? req.body.reason.trim() : '';

  if (!ADMIN_MUTABLE_SUBSCRIPTION_STATUSES.has(requestedStatus)) {
    res.status(400);
    throw new Error('Status langganan harus ACTIVE atau SUSPENDED');
  }
  if (requestedStatus === 'SUSPENDED' && reason.length === 0) {
    res.status(400);
    throw new Error('Alasan penangguhan langganan wajib diisi');
  }

  const finalReason = reason || 'Langganan diaktifkan kembali oleh admin';
  const { updated, meta } = await runSubscriptionAdminMutation(id, req.user.id, (current) => {
    const previousStatus = String(current.status).toUpperCase();
    if (requestedStatus === 'SUSPENDED') {
      if (previousStatus === 'SUSPENDED') {
        const err = new Error('Langganan sudah dalam status ditangguhkan');
        err.statusCode = 409;
        throw err;
      }
      if (previousStatus !== 'ACTIVE') {
        const err = new Error('Hanya langganan aktif yang dapat ditangguhkan');
        err.statusCode = 409;
        throw err;
      }
    } else {
      if (previousStatus === 'ACTIVE') {
        const err = new Error('Langganan sudah aktif');
        err.statusCode = 409;
        throw err;
      }
      if (previousStatus !== 'SUSPENDED') {
        const err = new Error('Hanya langganan yang ditangguhkan yang dapat diaktifkan kembali');
        err.statusCode = 409;
        throw err;
      }
    }

    return {
      sql: `UPDATE subscriptions
            SET status = $1,
                auto_renew = CASE WHEN $1 = 'SUSPENDED' THEN false ELSE auto_renew END,
                updated_at = NOW()
            WHERE id = $2
            RETURNING *`,
      params: [requestedStatus, id],
      historyReason: requestedStatus === 'SUSPENDED'
        ? `Ditangguhkan oleh admin: ${finalReason}`
        : `Diaktifkan kembali oleh admin: ${finalReason}`,
      meta: { previousStatus },
    };
  });

  await writeAuditLog({
    actor: req.user,
    action: requestedStatus === 'SUSPENDED' ? 'SUBSCRIPTION_SUSPENDED' : 'SUBSCRIPTION_ACTIVATED',
    entityType: 'SUBSCRIPTION',
    entityId: updated.id,
    reason: finalReason,
    details: requestedStatus === 'SUSPENDED'
      ? `Langganan ${updated.id} ditangguhkan: ${finalReason}`
      : `Langganan ${updated.id} diaktifkan kembali`,
    metadata: {
      subscriptionId: updated.id,
      organizerId: updated.organizer_id,
      planId: updated.plan_id,
      previousStatus: meta.previousStatus,
      newStatus: requestedStatus,
    },
  });

  const updatedIso = updated.updated_at instanceof Date
    ? updated.updated_at.toISOString()
    : String(updated.updated_at || '');
  await notify({
    userId: updated.organizer_id,
    category: 'SUBSCRIPTION',
    title: requestedStatus === 'SUSPENDED'
      ? 'Langganan ditangguhkan'
      : 'Langganan diaktifkan kembali',
    body: requestedStatus === 'SUSPENDED'
      ? `Langganan Anda ditangguhkan oleh admin. Alasan: ${finalReason}`
      : 'Langganan Anda telah diaktifkan kembali oleh admin.',
    targetUrl: '/organizer/subscription',
    metadata: {
      subscriptionId: updated.id,
      status: String(updated.status).toLowerCase(),
    },
    dedupeKey: `subscription-status:${updated.id}:${requestedStatus}:${updatedIso}`,
  });

  res.json({
    success: true,
    message: requestedStatus === 'SUSPENDED'
      ? 'Langganan berhasil ditangguhkan'
      : 'Langganan berhasil diaktifkan kembali',
    subscription: serializeAdminSubscriptionMutation(updated),
  });
});

/**
 * POST /api/admin/subscriptions/:id/extend
 * Memperpanjang masa aktif langganan Organizer secara administratif.
 */
const extendAdminSubscription = asyncHandler(async (req, res) => {
  const { id } = req.params;
  const rawDays = req.body?.days ?? req.body?.additional_days;
  const days = Number(rawDays);
  const reason = typeof req.body?.reason === 'string' ? req.body.reason.trim() : '';

  if (!Number.isInteger(days) || days < 1 || days > MAX_EXTENSION_DAYS) {
    res.status(400);
    throw new Error(`Jumlah hari perpanjangan harus bilangan bulat 1-${MAX_EXTENSION_DAYS} hari`);
  }
  if (reason.length === 0) {
    res.status(400);
    throw new Error('Alasan perpanjangan langganan wajib diisi');
  }

  const { updated, meta } = await runSubscriptionAdminMutation(id, req.user.id, (current) => {
    const currentStatus = String(current.status).toUpperCase();
    if (currentStatus === 'CANCELLED') {
      const err = new Error('Langganan yang sudah dibatalkan tidak dapat diperpanjang');
      err.statusCode = 409;
      throw err;
    }
    if (currentStatus === 'PENDING_PAYMENT') {
      const err = new Error('Langganan yang menunggu pembayaran tidak dapat diperpanjang');
      err.statusCode = 409;
      throw err;
    }
    if (currentStatus === 'SUSPENDED') {
      const err = new Error('Aktifkan langganan yang ditangguhkan terlebih dahulu sebelum memperpanjang');
      err.statusCode = 409;
      throw err;
    }

    const nowMs = Date.now();
    const currentEndMs = current.ends_at ? new Date(current.ends_at).getTime() : nowMs;
    const baseMs = Number.isFinite(currentEndMs) && currentEndMs > nowMs ? currentEndMs : nowMs;
    const newEndsAt = new Date(baseMs + days * 24 * 60 * 60 * 1000).toISOString();

    return {
      sql: `UPDATE subscriptions
            SET status = 'ACTIVE',
                ends_at = $1,
                updated_at = NOW()
            WHERE id = $2
            RETURNING *`,
      params: [newEndsAt, id],
      historyReason: `Perpanjang masa aktif ${days} hari: ${reason}`,
      meta: { previousEndsAt: current.ends_at, newEndsAt },
    };
  });

  await writeAuditLog({
    actor: req.user,
    action: 'SUBSCRIPTION_EXTENDED',
    entityType: 'SUBSCRIPTION',
    entityId: updated.id,
    reason,
    details: `Masa aktif langganan ${updated.id} diperpanjang ${days} hari`,
    metadata: {
      subscriptionId: updated.id,
      organizerId: updated.organizer_id,
      additionalDays: days,
      previousEndsAt: meta.previousEndsAt,
      newEndsAt: meta.newEndsAt,
    },
  });

  await notify({
    userId: updated.organizer_id,
    category: 'SUBSCRIPTION',
    title: 'Masa aktif langganan diperpanjang',
    body: `Masa aktif langganan Anda diperpanjang ${days} hari oleh admin.`,
    targetUrl: '/organizer/subscription',
    metadata: {
      subscriptionId: updated.id,
      additionalDays: days,
      endsAt: meta.newEndsAt,
    },
    dedupeKey: `subscription-extend:${updated.id}:${meta.newEndsAt}`,
  });

  res.json({
    success: true,
    message: `Masa aktif langganan diperpanjang ${days} hari`,
    subscription: serializeAdminSubscriptionMutation(updated),
  });
});

module.exports = {
  getMySubscription,
  subscribe,
  cancelSubscription,
  listMyPayments,
  getMySubscriptionPayment,
  simulateMySubscriptionPayment,
  listAdminSubscriptions,
  updateAdminSubscriptionStatus,
  extendAdminSubscription,
  loadPlanWithFeatures,
  toSubscriptionDto,
  addPlanDuration,
  priceFor,
};
