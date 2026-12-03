const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const {
  getMySubscription,
  subscribe,
  cancelSubscription,
  listMyPayments,
  getMySubscriptionPayment,
  simulateMySubscriptionPayment,
  listAdminSubscriptions,
  addPlanDuration,
} = require('../src/controllers/subscriptionController');

const createResponse = () => ({
  statusCode: 200,
  body: null,
  status(code) {
    this.statusCode = code;
    return this;
  },
  json(payload) {
    this.body = payload;
    return this;
  },
});

test('subscribe paket berbayar membuat invoice PENDING_PAYMENT dengan nomor VA simulasi tanpa mematikan paket aktif', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  const txQueries = [];

  db.pool.connect = async () => ({
    async query(sql, params = []) {
      txQueries.push({ sql, params });
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.includes("status = 'ACTIVE'") && sql.includes('FOR UPDATE')) {
        return { rows: [{ id: 'sub-free', organizer_id: 'org-1', plan_id: 'plan-free', status: 'ACTIVE' }] };
      }
      if (sql.includes("status = 'PENDING_PAYMENT'") && sql.includes('FOR UPDATE')) {
        return { rows: [] };
      }
      if (sql.startsWith('INSERT INTO subscriptions')) {
        return { rows: [{ id: 'sub-pro-pending' }] };
      }
      if (sql.startsWith('INSERT INTO subscription_payments')) {
        return {
          rows: [
            {
              id: 'pay-sub-1',
              subscription_id: 'sub-pro-pending',
              invoice_number: params[1],
              amount: 299000,
              method: 'SIMULATED_VIRTUAL_ACCOUNT',
              status: 'PENDING',
              payment_reference: params[5],
              paid_at: null,
              expires_at: params[7],
              created_at: '2026-12-03T10:00:00.000Z',
            },
          ],
        };
      }
      return { rows: [] };
    },
    release() {},
  });

  db.pool.query = async (sql) => {
    if (sql.startsWith('SELECT * FROM plans')) {
      return {
        rows: [
          {
            id: 'plan-pro',
            name: 'Professional',
            status: 'ACTIVE',
            is_free: false,
            price: '299000',
            duration_value: 3,
            duration_unit: 'MONTH',
            price_monthly: '299000',
            price_yearly: '2990000',
          },
        ],
      };
    }
    if (sql.includes("status = 'ACTIVE'")) {
      return {
        rows: [
          {
            id: 'sub-free',
            organizer_id: 'org-1',
            plan_id: 'plan-free',
            status: 'ACTIVE',
            billing_interval: 'MONTHLY',
            starts_at: '2026-11-01T00:00:00.000Z',
            ends_at: '2026-12-31T00:00:00.000Z',
            auto_renew: false,
          },
        ],
      };
    }
    if (sql.includes("status = 'PENDING_PAYMENT'")) {
      return {
        rows: [
          {
            id: 'sub-pro-pending',
            organizer_id: 'org-1',
            plan_id: 'plan-pro',
            status: 'PENDING_PAYMENT',
            pending_plan_name: 'Professional',
          },
        ],
      };
    }
    if (sql.includes('subscription_payments') && sql.includes('PENDING')) {
      return {
        rows: [
          {
            id: 'pay-sub-1',
            subscription_id: 'sub-pro-pending',
            invoice_number: 'INV-SUB-1',
            amount: '299000',
            method: 'SIMULATED_VIRTUAL_ACCOUNT',
            status: 'PENDING',
            payment_reference: 'SUB-INV-SUB-1',
            expires_at: '2026-12-04T10:00:00.000Z',
            created_at: '2026-12-03T10:00:00.000Z',
          },
        ],
      };
    }
    if (sql.includes('plan_features')) return { rows: [] };
    if (sql.includes('subscription_payments')) return { rows: [] };
    return { rows: [] };
  };

  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  const res = createResponse();
  await subscribe(
    {
      body: { planId: 'plan-pro', billingInterval: 'MONTHLY' },
      user: { id: 'org-1', role: 'organizer' },
    },
    res,
    (err) => {
      if (err) throw err;
    }
  );

  assert.equal(res.statusCode, 201);
  assert.equal(res.body.payment_status, 'pending_payment');
  assert.equal(res.body.payment.status, 'pending');
  assert.equal(res.body.payment.amount, 299000);
  const insertedSubscription = txQueries.find((q) =>
    q.sql.startsWith('INSERT INTO subscriptions')
  );
  assert.equal(
    new Date(insertedSubscription.params[5]).toISOString(),
    addPlanDuration(new Date(insertedSubscription.params[4]), 3, 'MONTH').toISOString()
  );
  assert.match(res.body.payment.virtual_account_number, /^88\d{14}$/);
  assert.equal(res.body.subscription.status, 'active');
  assert.equal(res.body.subscription.pending_payment.id, 'pay-sub-1');
  assert.ok(!txQueries.some((q) => q.sql.includes('UPDATE subscriptions') && q.params.includes('sub-free')));
});

test('simulateMySubscriptionPayment mengaktifkan paket dan mencatat platform_transactions saat berhasil', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  const txQueries = [];

  db.pool.connect = async () => ({
    async query(sql, params = []) {
      txQueries.push({ sql, params });
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.includes('FOR UPDATE OF sp, s')) {
        return {
          rows: [
            {
              id: 'pay-sub-1',
              subscription_id: 'sub-pro-pending',
              invoice_number: 'INV-SUB-1',
              amount: '299000',
              method: 'SIMULATED_VIRTUAL_ACCOUNT',
              status: 'PENDING',
              payment_reference: 'SUB-INV-SUB-1',
              expires_at: new Date(Date.now() + 3600000).toISOString(),
              organizer_id: 'org-1',
              plan_id: 'plan-pro',
              billing_interval: 'MONTHLY',
              subscription_status: 'PENDING_PAYMENT',
              plan_name: 'Professional',
              duration_value: 3,
              duration_unit: 'MONTH',
            },
          ],
        };
      }
      if (sql.startsWith('UPDATE subscription_payments')) {
        return {
          rows: [
            {
              id: 'pay-sub-1',
              subscription_id: 'sub-pro-pending',
              invoice_number: 'INV-SUB-1',
              amount: '299000',
              method: 'SIMULATED_VIRTUAL_ACCOUNT',
              status: 'PAID',
              payment_reference: 'SUB-INV-SUB-1',
              paid_at: params[0],
              expires_at: new Date(Date.now() + 3600000).toISOString(),
            },
          ],
        };
      }
      return { rows: [] };
    },
    release() {},
  });

  db.pool.query = async (sql) => {
    if (sql.includes("status = 'ACTIVE'")) {
      return {
        rows: [
          {
            id: 'sub-pro-pending',
            organizer_id: 'org-1',
            plan_id: 'plan-pro',
            status: 'ACTIVE',
            billing_interval: 'MONTHLY',
            starts_at: '2026-12-03T10:00:00.000Z',
            ends_at: '2027-01-03T10:00:00.000Z',
            auto_renew: false,
          },
        ],
      };
    }
    if (sql.startsWith('SELECT * FROM plans')) {
      return { rows: [{ id: 'plan-pro', name: 'Professional', status: 'ACTIVE', is_free: false, price_monthly: 299000 }] };
    }
    return { rows: [] };
  };

  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  const res = createResponse();
  await simulateMySubscriptionPayment(
    {
      body: { payment_id: 'pay-sub-1', simulate_success: true },
      user: { id: 'org-1', role: 'organizer' },
    },
    res,
    (err) => {
      if (err) throw err;
    }
  );

  assert.equal(res.statusCode, 200);
  assert.equal(res.body.success, true);
  assert.equal(res.body.payment.status, 'paid');
  assert.equal(res.body.subscription.status, 'active');
  assert.equal(res.body.subscription.plan.name, 'Professional');
  assert.ok(txQueries.some((q) => q.sql.includes('INSERT INTO platform_transactions')));
  const activation = txQueries.find((q) =>
    q.sql.includes("SET status = 'ACTIVE', starts_at")
  );
  assert.equal(
    new Date(activation.params[1]).toISOString(),
    addPlanDuration(new Date(activation.params[0]), 3, 'MONTH').toISOString()
  );
  assert.ok(txQueries.some((q) => q.sql.includes("SET status = 'ACTIVE'")));
});

test('addPlanDuration mendukung hari, minggu, bulan, tahun, dan akhir bulan', () => {
  assert.equal(
    addPlanDuration(new Date('2026-01-31T12:00:00.000Z'), 1, 'MONTH').toISOString(),
    '2026-02-28T12:00:00.000Z'
  );
  assert.equal(
    addPlanDuration(new Date('2026-12-03T00:00:00.000Z'), 3, 'MONTH').toISOString(),
    '2027-03-03T00:00:00.000Z'
  );
  assert.equal(
    addPlanDuration(new Date('2026-12-03T00:00:00.000Z'), 2, 'WEEK').toISOString(),
    '2026-12-17T00:00:00.000Z'
  );
  assert.equal(
    addPlanDuration(new Date('2026-12-03T00:00:00.000Z'), 1, 'YEAR').toISOString(),
    '2027-12-03T00:00:00.000Z'
  );
});

test('simulateMySubscriptionPayment menolak akses organizer lain (403) dan mencatat FAILED saat simulasi gagal', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  let currentPaymentStatus = 'PENDING';

  db.pool.connect = async () => ({
    async query(sql) {
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.includes('FOR UPDATE OF sp, s')) {
        return {
          rows: [
            {
              id: 'pay-sub-1',
              subscription_id: 'sub-pro-pending',
              invoice_number: 'INV-SUB-1',
              amount: '299000',
              method: 'SIMULATED_VIRTUAL_ACCOUNT',
              status: currentPaymentStatus,
              payment_reference: 'SUB-INV-SUB-1',
              expires_at: new Date(Date.now() + 3600000).toISOString(),
              organizer_id: 'org-owner',
              plan_id: 'plan-pro',
              billing_interval: 'MONTHLY',
              subscription_status: 'PENDING_PAYMENT',
              plan_name: 'Professional',
            },
          ],
        };
      }
      if (sql.startsWith('UPDATE subscription_payments')) {
        currentPaymentStatus = 'FAILED';
        return {
          rows: [
            {
              id: 'pay-sub-1',
              subscription_id: 'sub-pro-pending',
              invoice_number: 'INV-SUB-1',
              amount: '299000',
              method: 'SIMULATED_VIRTUAL_ACCOUNT',
              status: 'FAILED',
              payment_reference: 'SUB-INV-SUB-1',
              expires_at: new Date(Date.now() + 3600000).toISOString(),
            },
          ],
        };
      }
      return { rows: [] };
    },
    release() {},
  });

  db.pool.query = async () => ({ rows: [] });
  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  const forbiddenRes = createResponse();
  let forbiddenErr = null;
  await simulateMySubscriptionPayment(
    {
      body: { payment_id: 'pay-sub-1', simulate_success: true },
      user: { id: 'org-intruder', role: 'organizer' },
    },
    forbiddenRes,
    (err) => {
      forbiddenErr = err;
    }
  );
  assert.equal(forbiddenRes.statusCode, 403);
  assert.ok(forbiddenErr instanceof Error);

  const failedRes = createResponse();
  await simulateMySubscriptionPayment(
    {
      body: { payment_id: 'pay-sub-1', simulate_success: false },
      user: { id: 'org-owner', role: 'organizer' },
    },
    failedRes,
    (err) => {
      if (err) throw err;
    }
  );
  assert.equal(failedRes.statusCode, 200);
  assert.equal(failedRes.body.payment.status, 'failed');
});

test('getMySubscriptionPayment, listMyPayments, getMySubscription, dan listAdminSubscriptions mengembalikan DTO lengkap', async (t) => {
  const originalQuery = db.pool.query;
  db.pool.query = async (sql) => {
    if (sql.includes('WHERE sp.id = $1')) {
      return {
        rows: [
          {
            id: 'pay-1',
            subscription_id: 'sub-1',
            invoice_number: 'INV-SUB-1',
            amount: '299000',
            method: 'SIMULATED_VIRTUAL_ACCOUNT',
            status: 'PENDING',
            payment_reference: 'SUB-INV-SUB-1',
            organizer_id: 'org-1',
            plan_name: 'Professional',
            subscription_status: 'PENDING_PAYMENT',
          },
        ],
      };
    }
    if (sql.includes('WHERE s.organizer_id = $1')) {
      return {
        rows: [
          {
            id: 'pay-1',
            subscription_id: 'sub-1',
            invoice_number: 'INV-SUB-1',
            amount: '299000',
            method: 'SIMULATED_VIRTUAL_ACCOUNT',
            status: 'PAID',
            payment_reference: 'SUB-INV-SUB-1',
            plan_name: 'Professional',
            subscription_status: 'ACTIVE',
            paid_at: '2026-12-03T10:00:00.000Z',
            created_at: '2026-12-03T09:50:00.000Z',
          },
        ],
      };
    }
    if (sql.includes('LEFT JOIN LATERAL')) {
      return {
        rows: [
          {
            id: 'sub-1',
            organizer_id: 'org-1',
            organizer_name: 'EO Nusantara',
            organizer_email: 'eo@example.com',
            plan_id: 'plan-pro',
            plan_name: 'Professional',
            status: 'ACTIVE',
            billing_interval: 'MONTHLY',
            starts_at: '2026-11-01T00:00:00.000Z',
            ends_at: '2026-12-31T00:00:00.000Z',
            auto_renew: false,
            last_payment_amount: '299000.00',
            last_payment_date: '2026-11-01T00:05:00.000Z',
            created_at: '2026-11-01T00:00:00.000Z',
          },
        ],
      };
    }
    if (sql.includes('COUNT(*)::bigint')) {
      return { rows: [{ total: '1' }] };
    }
    if (sql.includes("status = 'ACTIVE'")) {
      return {
        rows: [
          {
            id: 'sub-1',
            organizer_id: 'org-1',
            plan_id: 'plan-pro',
            status: 'ACTIVE',
            billing_interval: 'MONTHLY',
            starts_at: '2026-11-01T00:00:00.000Z',
            ends_at: '2026-12-31T00:00:00.000Z',
            auto_renew: false,
          },
        ],
      };
    }
    if (sql.startsWith('SELECT * FROM plans')) {
      return { rows: [{ id: 'plan-pro', name: 'Professional', status: 'ACTIVE', is_free: false, price_monthly: 299000 }] };
    }
    return { rows: [] };
  };
  t.after(() => {
    db.pool.query = originalQuery;
  });

  const payDetailRes = createResponse();
  await getMySubscriptionPayment(
    { params: { id: 'pay-1' }, user: { id: 'org-1' } },
    payDetailRes,
    (err) => { if (err) throw err; }
  );
  assert.equal(payDetailRes.body.payment.plan_name, 'Professional');
  assert.match(payDetailRes.body.payment.virtual_account_number, /^88\d{14}$/);

  const paymentsRes = createResponse();
  await listMyPayments({ user: { id: 'org-1' } }, paymentsRes, (err) => { if (err) throw err; });
  assert.equal(paymentsRes.body.payments[0].plan_name, 'Professional');
  assert.equal(paymentsRes.body.payments[0].payment_method, 'Virtual Account (Simulasi)');

  const mySubRes = createResponse();
  await getMySubscription({ user: { id: 'org-1' } }, mySubRes, (err) => { if (err) throw err; });
  assert.equal(mySubRes.body.subscription.plan.name, 'Professional');
  assert.equal(mySubRes.body.subscription.ends_at, '2026-12-31T00:00:00.000Z');

  const adminListRes = createResponse();
  await listAdminSubscriptions({ query: {} }, adminListRes, (err) => { if (err) throw err; });
  assert.equal(adminListRes.body.subscriptions[0].last_payment_amount, 299000);
  assert.equal(adminListRes.body.subscriptions[0].last_payment_date, '2026-11-01T00:05:00.000Z');
  assert.equal(adminListRes.body.subscriptions[0].starts_at, '2026-11-01T00:00:00.000Z');
  assert.equal(adminListRes.body.subscriptions[0].ends_at, '2026-12-31T00:00:00.000Z');
});

test('cancelSubscription membatalkan invoice PENDING/FAILED dan simulateMySubscriptionPayment menolak langganan CANCELLED/SUSPENDED', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  const executedQueries = [];

  db.pool.query = async (sql, params = []) => {
    executedQueries.push({ sql, params });
    if (sql.includes("status = 'ACTIVE'")) {
      return {
        rows: [
          {
            id: 'sub-active-1',
            organizer_id: 'org-1',
            plan_id: 'plan-pro',
            status: 'ACTIVE',
            billing_interval: 'MONTHLY',
            starts_at: '2026-12-01T00:00:00.000Z',
            ends_at: '2027-01-01T00:00:00.000Z',
            auto_renew: true,
          },
        ],
      };
    }
    if (sql.startsWith('SELECT * FROM plans')) {
      return {
        rows: [{ id: 'plan-pro', name: 'Professional', status: 'ACTIVE', is_free: false, price_monthly: 299000 }],
      };
    }
    return { rows: [] };
  };

  let mockedParentStatus = 'CANCELLED';
  db.pool.connect = async () => ({
    async query(sql) {
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.includes('FOR UPDATE OF sp, s')) {
        return {
          rows: [
            {
              id: 'pay-sub-stale',
              subscription_id: 'sub-stale',
              invoice_number: 'INV-SUB-STALE',
              amount: '299000',
              method: 'SIMULATED_VIRTUAL_ACCOUNT',
              status: 'PENDING',
              payment_reference: 'SUB-INV-STALE',
              expires_at: new Date(Date.now() + 3600000).toISOString(),
              organizer_id: 'org-1',
              plan_id: 'plan-pro',
              billing_interval: 'MONTHLY',
              subscription_status: mockedParentStatus,
              plan_name: 'Professional',
            },
          ],
        };
      }
      return { rows: [] };
    },
    release() {},
  });

  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  const cancelRes = createResponse();
  await cancelSubscription(
    { user: { id: 'org-1', role: 'organizer' } },
    cancelRes,
    (err) => {
      if (err) throw err;
    }
  );
  assert.equal(cancelRes.statusCode, 200);
  assert.equal(cancelRes.body.success, true);
  assert.ok(
    executedQueries.some(
      (q) =>
        q.sql.includes("UPDATE subscription_payments SET status = 'CANCELLED'") &&
        q.sql.includes("status IN ('PENDING', 'FAILED')") &&
        q.params[0] === 'sub-active-1'
    )
  );

  for (const status of ['CANCELLED', 'SUSPENDED']) {
    mockedParentStatus = status;
    const simRes = createResponse();
    let caughtError = null;
    await simulateMySubscriptionPayment(
      {
        body: { payment_id: 'pay-sub-stale', simulate_success: true },
        user: { id: 'org-1', role: 'organizer' },
      },
      simRes,
      (err) => {
        caughtError = err;
      }
    );
    assert.equal(simRes.statusCode, 409);
    assert.ok(caughtError instanceof Error);
  }
});

test('listAdminSubscriptions menyertakan change_history & payment_history dan listMyPayments memformat metode FREE', async (t) => {
  const originalQuery = db.pool.query;

  db.pool.query = async (sql) => {
    if (sql.includes('LEFT JOIN LATERAL')) {
      return {
        rows: [
          {
            id: 'sub-1',
            organizer_id: 'org-1',
            organizer_name: 'EO Nusantara',
            organizer_email: 'eo@example.com',
            plan_id: 'plan-pro',
            plan_name: 'Professional',
            status: 'ACTIVE',
            billing_interval: 'MONTHLY',
            starts_at: '2026-11-01T00:00:00.000Z',
            ends_at: '2027-01-01T00:00:00.000Z',
            auto_renew: true,
            last_payment_amount: '299000.00',
            last_payment_date: '2026-12-01T00:05:00.000Z',
            created_at: '2026-11-01T00:00:00.000Z',
          },
        ],
      };
    }
    if (sql.includes('COUNT(*)::bigint')) {
      return { rows: [{ total: '1' }] };
    }
    if (sql.includes('FROM subscription_history sh')) {
      return {
        rows: [
          {
            id: 'hist-1',
            subscription_id: 'sub-1',
            from_plan_name: null,
            to_plan_name: 'Starter (Gratis)',
            reason: 'Langganan baru Starter (Gratis)',
            created_at: '2026-11-01T00:00:00.000Z',
          },
          {
            id: 'hist-2',
            subscription_id: 'sub-1',
            from_plan_name: 'Starter (Gratis)',
            to_plan_name: 'Professional',
            reason: 'Pembayaran paket Professional berhasil',
            created_at: '2026-12-01T00:05:00.000Z',
          },
        ],
      };
    }
    if (sql.includes('FROM subscription_payments sp') && sql.includes('ANY($1::uuid[])')) {
      return {
        rows: [
          {
            id: 'pay-2',
            subscription_id: 'sub-1',
            invoice_number: 'INV-SUB-2',
            amount: '299000.00',
            method: 'SIMULATED_VIRTUAL_ACCOUNT',
            status: 'PAID',
            paid_at: '2026-12-01T00:05:00.000Z',
            created_at: '2026-12-01T00:00:00.000Z',
          },
          {
            id: 'pay-1',
            subscription_id: 'sub-1',
            invoice_number: 'INV-SUB-1',
            amount: '0',
            method: 'FREE',
            status: 'PAID',
            paid_at: '2026-11-01T00:00:00.000Z',
            created_at: '2026-11-01T00:00:00.000Z',
          },
        ],
      };
    }
    if (sql.includes('WHERE s.organizer_id = $1')) {
      return {
        rows: [
          {
            id: 'pay-free',
            subscription_id: 'sub-free',
            invoice_number: 'INV-SUB-FREE',
            amount: '0',
            method: 'FREE',
            status: 'PAID',
            payment_reference: 'SUB-INV-SUB-FREE',
            plan_name: 'Starter (Gratis)',
            subscription_status: 'ACTIVE',
            paid_at: '2026-11-01T00:00:00.000Z',
            created_at: '2026-11-01T00:00:00.000Z',
          },
        ],
      };
    }
    return { rows: [] };
  };

  t.after(() => {
    db.pool.query = originalQuery;
  });

  const adminRes = createResponse();
  await listAdminSubscriptions({ query: {} }, adminRes, (err) => {
    if (err) throw err;
  });
  const item = adminRes.body.subscriptions[0];
  assert.equal(item.change_history.length, 2);
  assert.equal(item.change_history[0].from_plan, 'Paket Awal');
  assert.equal(item.change_history[0].to_plan, 'Starter (Gratis)');
  assert.equal(item.change_history[1].from_plan, 'Starter (Gratis)');
  assert.equal(item.change_history[1].to_plan, 'Professional');
  assert.equal(item.payment_history.length, 2);
  assert.equal(item.payment_history[0].invoice_number, 'INV-SUB-2');
  assert.equal(item.payment_history[0].payment_method, 'Virtual Account (Simulasi)');
  assert.equal(item.payment_history[1].payment_method, 'Gratis (Aktivasi Langsung)');

  const orgPaymentsRes = createResponse();
  await listMyPayments({ user: { id: 'org-1' } }, orgPaymentsRes, (err) => {
    if (err) throw err;
  });
  assert.equal(orgPaymentsRes.body.payments[0].plan_name, 'Starter (Gratis)');
  assert.equal(orgPaymentsRes.body.payments[0].payment_method, 'Gratis (Aktivasi Langsung)');
});
