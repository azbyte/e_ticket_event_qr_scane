const { getOne } = require('../config/db');
const { getSchemaCapabilities } = require('./schemaCapabilities');

const FREE_TICKET_LIMIT = 100;
/** Batas pembuatan event untuk paket gratis (aturan produk yang berlaku). */
const FREE_EVENT_QUOTA = 100;
/** Horizon masa aktif paket berbasis kuota (praktis tanpa batas waktu). */
const QUOTA_PLAN_OPEN_END_YEARS = 100;

const PLAN_BILLING_MODE = Object.freeze({
  DURATION: 'DURATION',
  EVENT_QUOTA: 'EVENT_QUOTA',
});

const DURATION_UNITS = Object.freeze(['DAY', 'WEEK', 'MONTH', 'YEAR']);

/**
 * Menormalkan nilai mekanisme paket. Nilai kosong/asing dianggap `DURATION`
 * agar paket lama (yang belum memiliki kolom `billing_mode`) tetap berperilaku
 * seperti sebelumnya.
 */
const normalizeBillingMode = (value) => {
  const normalized = String(value || '').trim().toUpperCase();
  return normalized === PLAN_BILLING_MODE.EVENT_QUOTA
    ? PLAN_BILLING_MODE.EVENT_QUOTA
    : PLAN_BILLING_MODE.DURATION;
};

/**
 * Menambahkan durasi paket ke sebuah tanggal. Mendukung satuan hari, minggu,
 * bulan, dan tahun; akhir bulan dijepit ke hari terakhir bulan tujuan.
 */
const addPlanDuration = (date, durationValue = 1, durationUnit = 'MONTH') => {
  const count = Number(durationValue);
  const unit = String(durationUnit || 'MONTH').toUpperCase();
  if (!Number.isSafeInteger(count) || count < 1) {
    throw new Error('Durasi paket harus berupa bilangan bulat positif');
  }
  const next = new Date(date);
  if (!Number.isFinite(next.getTime())) {
    throw new Error('Tanggal mulai langganan tidak valid');
  }
  if (unit === 'DAY' || unit === 'WEEK') {
    next.setUTCDate(next.getUTCDate() + count * (unit === 'WEEK' ? 7 : 1));
  } else if (unit === 'MONTH' || unit === 'YEAR') {
    const originalDay = next.getUTCDate();
    const months = count * (unit === 'YEAR' ? 12 : 1);
    if (!Number.isSafeInteger(months)) {
      throw new Error('Durasi paket terlalu besar');
    }
    next.setUTCDate(1);
    next.setUTCMonth(next.getUTCMonth() + months);
    const lastDay = new Date(Date.UTC(
      next.getUTCFullYear(),
      next.getUTCMonth() + 1,
      0
    )).getUTCDate();
    next.setUTCDate(Math.min(originalDay, lastDay));
  } else {
    throw new Error('Satuan durasi paket tidak valid');
  }
  if (!Number.isFinite(next.getTime())) {
    throw new Error('Masa aktif paket berada di luar rentang tanggal yang didukung');
  }
  return next;
};

/** `ends_at` paket berbasis kuota: horizon jauh, bukan masa aktif nyata. */
const quotaPlanOpenEnd = (start) => {
  const next = new Date(start);
  if (!Number.isFinite(next.getTime())) {
    throw new Error('Tanggal mulai langganan tidak valid');
  }
  next.setUTCFullYear(next.getUTCFullYear() + QUOTA_PLAN_OPEN_END_YEARS);
  if (!Number.isFinite(next.getTime())) {
    throw new Error('Masa aktif paket berada di luar rentang tanggal yang didukung');
  }
  return next;
};

/**
 * Menentukan `ends_at` langganan sesuai mekanisme paket.
 * - `EVENT_QUOTA`: horizon jauh karena paket dibatasi kuota, bukan waktu.
 * - `DURATION`: `starts_at` + durasi terkonfigurasi.
 */
const resolveSubscriptionEnd = (start, plan, interval = 'MONTHLY') => {
  if (normalizeBillingMode(plan?.billing_mode) === PLAN_BILLING_MODE.EVENT_QUOTA) {
    return quotaPlanOpenEnd(start);
  }
  const value = Number(plan?.duration_value) || 1;
  const unit = String(
    plan?.duration_unit || (String(interval).toUpperCase() === 'YEARLY' ? 'YEAR' : 'MONTH')
  ).toUpperCase();
  return addPlanDuration(start, value, unit);
};

/** Kuota event efektif sebuah paket (paket gratis selalu dibatasi 100). */
const resolveEventsQuota = (plan) => {
  const configured = Number(plan?.events_quota);
  const hasConfigured = Number.isSafeInteger(configured) && configured > 0;
  if (plan?.is_free) {
    return hasConfigured ? Math.min(configured, FREE_EVENT_QUOTA) : FREE_EVENT_QUOTA;
  }
  return hasConfigured ? configured : 0;
};

/**
 * Ringkasan pemakaian kuota event untuk sebuah paket. Fungsi murni agar mudah
 * diuji dan dipakai ulang oleh DTO API.
 *
 * Paket gratis selalu dianggap berbasis kuota (maks 100 event) walau kolom
 * `billing_mode` berisi `DURATION`, sehingga aturan produk tetap berlaku untuk
 * data lama.
 */
const describePlanUsage = (plan, eventsUsed = 0) => {
  const mode = normalizeBillingMode(plan?.billing_mode);
  if (mode !== PLAN_BILLING_MODE.EVENT_QUOTA && plan?.is_free !== true) {
    return {
      billing_mode: 'duration',
      events_quota: null,
      events_used: 0,
      events_remaining: null,
      time_unlimited: false,
    };
  }
  const quota = resolveEventsQuota(plan);
  const used = Math.max(Number(eventsUsed) || 0, 0);
  return {
    billing_mode: 'event_quota',
    events_quota: quota,
    events_used: used,
    events_remaining: Math.max(quota - used, 0),
    time_unlimited: true,
  };
};

const getTicketLimitForOrganizer = async (organizerId, client = null) => {
  const sql = `
    SELECT pl.is_free, pl.max_tickets_per_event
    FROM subscriptions s
    JOIN plans pl ON pl.id = s.plan_id
    WHERE s.organizer_id = $1
      AND s.status = 'ACTIVE'
      AND s.starts_at <= NOW()
      AND s.ends_at > NOW()
    ORDER BY s.created_at DESC
    LIMIT 1`;
  const row = client
    ? (await client.query(sql, [organizerId])).rows[0]
    : await getOne(sql, [organizerId]);
  if (!row || row.is_free) return FREE_TICKET_LIMIT;
  const limit = Number(row.max_tickets_per_event);
  return Number.isSafeInteger(limit) && limit > 0 ? limit : FREE_TICKET_LIMIT;
};

const ticketQuotaAfterChange = (currentTotal, currentQuota, nextQuota) =>
  Number(currentTotal) - Number(currentQuota) + Number(nextQuota);

/**
 * Langganan aktif beserta konfigurasi paket. Untuk paket berbasis kuota, masa
 * aktif tidak dipakai sebagai syarat (kuota yang menentukan), sehingga
 * `ends_at` tidak boleh membuat paket dianggap habis lebih awal.
 *
 * Kolom jenis paket hanya dirujuk bila database sudah dimigrasikan; sebelum
 * itu dipakai nilai tetap `DURATION`/`0` agar query tidak gagal (perilaku lama).
 */
const buildActiveSubscriptionSql = (capabilities) => {
  const selectExtras = capabilities.eventQuota
    ? 's.events_used, pl.billing_mode, pl.events_quota'
    : "'DURATION' AS billing_mode, NULL::integer AS events_quota, 0 AS events_used";
  const activeWindow = capabilities.eventQuota
    ? "(pl.billing_mode = 'EVENT_QUOTA' OR s.ends_at > NOW())"
    : 's.ends_at > NOW()';
  return `
  SELECT s.id AS subscription_id, s.organizer_id, s.plan_id, s.status,
         s.starts_at, s.ends_at, ${selectExtras},
         pl.name AS plan_name, pl.is_free, pl.max_tickets_per_event
  FROM subscriptions s
  JOIN plans pl ON pl.id = s.plan_id
  WHERE s.organizer_id = $1
    AND s.status = 'ACTIVE'
    AND s.starts_at <= NOW()
    AND ${activeWindow}
  ORDER BY s.created_at DESC
  LIMIT 1`;
};

const loadActiveSubscription = async (organizerId, client = null, { lock = false } = {}) => {
  const capabilities = await getSchemaCapabilities();
  const base = buildActiveSubscriptionSql(capabilities);
  const sql = lock ? `${base} FOR UPDATE OF s` : base;
  if (client) {
    const result = await client.query(sql, [organizerId]);
    return result.rows[0] || null;
  }
  return getOne(sql, [organizerId]);
};

const countOrganizerEvents = async (organizerId, client = null) => {
  const sql = 'SELECT COUNT(*)::integer AS total FROM events WHERE created_by = $1';
  const row = client
    ? (await client.query(sql, [organizerId])).rows[0]
    : await getOne(sql, [organizerId]);
  return Number(row?.total) || 0;
};

/**
 * Status kuota pembuatan event Organizer.
 *
 * - Tanpa langganan aktif → tier gratis: maksimal `FREE_EVENT_QUOTA` event,
 *   dihitung dari jumlah event milik Organizer.
 * - Langganan `EVENT_QUOTA` → memakai counter `subscriptions.events_used`
 *   (sumber kebenaran tunggal, dinaikkan atomik saat event dibuat).
 * - Langganan `DURATION` → tidak ada batas jumlah event (hanya masa aktif).
 */
const getEventQuotaState = async (organizerId, client = null) => {
  const row = await loadActiveSubscription(organizerId, client, { lock: Boolean(client) });
  if (!row) {
    // Tier gratis tidak punya baris langganan untuk dikunci, sehingga dipakai
    // advisory lock per-Organizer di dalam transaksi agar dua request bersamaan
    // tidak sama-sama lolos pada sisa kuota terakhir.
    if (client) {
      await client.query('SELECT pg_advisory_xact_lock(hashtext($1))', [
        `event-quota:${organizerId}`,
      ]);
    }
    const used = await countOrganizerEvents(organizerId, client);
    const usage = describePlanUsage(
      { billing_mode: PLAN_BILLING_MODE.EVENT_QUOTA, is_free: true },
      used
    );
    return {
      ...usage,
      organizer_id: organizerId,
      subscription_id: null,
      plan_id: null,
      plan_name: 'Paket Gratis',
      is_free_tier: true,
      unlimited: false,
      ends_at: null,
    };
  }
  // Sebelum migration diterapkan, `subscriptions.events_used` belum ada. Untuk
  // paket gratis, pemakaian dihitung dari jumlah event Organizer agar angka yang
  // ditampilkan (dan batas yang ditegakkan) tetap akurat.
  const capabilities = await getSchemaCapabilities();
  const needsCountedUsage = !capabilities.subscriptionEventsUsed && row.is_free === true;
  const usedEvents = needsCountedUsage
    ? await countOrganizerEvents(organizerId, client)
    : row.events_used;
  const usage = describePlanUsage(row, usedEvents);
  return {
    ...usage,
    organizer_id: organizerId,
    subscription_id: row.subscription_id,
    plan_id: row.plan_id,
    plan_name: row.plan_name,
    is_free_tier: false,
    unlimited: usage.billing_mode === 'duration',
    ends_at: row.ends_at,
  };
};

/**
 * Melempar error 409 bila kuota pembuatan event sudah habis. Wajib dipanggil di
 * dalam transaksi yang mengunci baris langganan (`FOR UPDATE`) agar dua request
 * bersamaan tidak dapat melewati batas.
 */
const assertEventQuotaAvailable = async (organizerId, client = null) => {
  const state = await getEventQuotaState(organizerId, client);
  if (!state.unlimited && state.events_remaining <= 0) {
    const error = new Error(
      `Kuota pembuatan event paket Anda sudah habis (${state.events_quota} event terpakai). `
      + 'Ganti atau perpanjang paket untuk membuat event baru.'
    );
    error.statusCode = 409;
    error.code = 'EVENT_QUOTA_EXHAUSTED';
    error.quota = {
      billing_mode: state.billing_mode,
      events_quota: state.events_quota,
      events_used: state.events_used,
      events_remaining: state.events_remaining,
    };
    throw error;
  }
  return state;
};

/**
 * Mencatat pemakaian satu kuota event. Dipanggil setelah baris event berhasil
 * dibuat di dalam transaksi yang sama sehingga penulisan event dan pemakaian
 * kuota tidak pernah terpisah (aman terhadap retry maupun request bersamaan).
 */
const consumeEventQuota = async (state, client) => {
  if (!state || state.unlimited || !state.subscription_id) return state;
  // Pengaman tambahan: tanpa kolom `subscriptions.events_used` penulisan counter
  // tidak mungkin dilakukan, dan kuota memang tidak ditegakkan (perilaku lama).
  const capabilities = await getSchemaCapabilities();
  if (!capabilities.subscriptionEventsUsed) return state;
  const result = await client.query(
    `UPDATE subscriptions
     SET events_used = events_used + 1,
         updated_at = NOW()
     WHERE id = $1 AND events_used < $2
     RETURNING events_used`,
    [state.subscription_id, state.events_quota]
  );
  const updated = result.rows[0];
  if (!updated) {
    const error = new Error(
      'Kuota pembuatan event paket Anda sudah habis. Ganti atau perpanjang paket untuk membuat event baru.'
    );
    error.statusCode = 409;
    error.code = 'EVENT_QUOTA_EXHAUSTED';
    throw error;
  }
  const used = Number(updated.events_used) || 0;
  return {
    ...state,
    events_used: used,
    events_remaining: Math.max(state.events_quota - used, 0),
  };
};

module.exports = {
  FREE_TICKET_LIMIT,
  FREE_EVENT_QUOTA,
  QUOTA_PLAN_OPEN_END_YEARS,
  PLAN_BILLING_MODE,
  DURATION_UNITS,
  normalizeBillingMode,
  addPlanDuration,
  quotaPlanOpenEnd,
  resolveSubscriptionEnd,
  resolveEventsQuota,
  describePlanUsage,
  getTicketLimitForOrganizer,
  ticketQuotaAfterChange,
  loadActiveSubscription,
  countOrganizerEvents,
  getEventQuotaState,
  assertEventQuotaAvailable,
  consumeEventQuota,
};

