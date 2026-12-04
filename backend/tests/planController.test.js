const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const {
  validatePlanPayload,
  toPlanDto,
  createPlan,
} = require('../src/controllers/planController');
const {
  isSchemaCapabilityQuery,
  schemaCapabilityRows,
  resetSchemaCapabilitiesCache,
} = require('./helpers/schemaCapabilitiesStub');

test('paket menerima harga, durasi fleksibel, benefit, dan batas tiket terkonfigurasi', () => {
  const errors = validatePlanPayload({
    name: 'Professional',
    isFree: false,
    price: 250000,
    durationValue: 3,
    durationUnit: 'MONTH',
    maxTicketsPerEvent: 500,
    features: { has_advanced_reports: true },
  });

  assert.deepEqual(errors, []);
});

test('paket menolak durasi tidak valid dan paket gratis di atas 100 tiket', () => {
  const invalidDuration = validatePlanPayload({
    name: 'Paket Salah',
    isFree: false,
    price: 10000,
    durationValue: 0,
    durationUnit: 'DECADE',
  });
  const invalidFreeLimit = validatePlanPayload({
    name: 'Gratis',
    isFree: true,
    price: 0,
    maxTicketsPerEvent: 101,
  });

  assert.ok(invalidDuration.some((error) => error.includes('durationValue')));
  assert.ok(invalidDuration.some((error) => error.includes('durationUnit')));
  assert.ok(invalidFreeLimit.some((error) => error.includes('100 tiket')));
});

test('DTO paket mengirim harga dan durasi dari record database', () => {
  const plan = toPlanDto({
    id: 'plan-id',
    name: 'Professional',
    description: 'Paket',
    status: 'ACTIVE',
    is_free: false,
    price: '250000.00',
    duration_value: 3,
    duration_unit: 'MONTH',
    price_monthly: '250000.00',
    price_yearly: null,
    max_tickets_per_event: 500,
  }, [{ key: 'has_advanced_reports', value: true }]);

  assert.equal(plan.price, 250000);
  assert.equal(plan.duration_value, 3);
  assert.equal(plan.duration_unit, 'month');
  assert.equal(plan.max_tickets_per_event, 500);
  assert.deepEqual(plan.features, { has_advanced_reports: true });
});

test('createPlan menyimpan harga, durasi, limit, dan benefit pada tabel paket', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  const statements = [];
  let insertedPlan;

  db.pool.query = async (sql) => {
    if (sql.includes('plan_features')) return { rows: [] };
    return { rows: [] };
  };
  db.pool.connect = async () => ({
    async query(sql, params = []) {
      statements.push({ sql, params });
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.startsWith('INSERT INTO plans')) {
        insertedPlan = {
          id: 'plan-created',
          name: params[0],
          description: params[1],
          status: params[2],
          is_free: params[3],
          price: params[4],
          duration_value: params[5],
          duration_unit: params[6],
          price_monthly: params[7],
          price_yearly: params[8],
          max_active_events: params[9],
          max_tickets_per_event: params[10],
          max_staff_per_event: params[11],
        };
        return { rows: [insertedPlan] };
      }
      return { rows: [] };
    },
    release() {},
  });
  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  const res = {
    statusCode: 200,
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
  let capturedError;
  await createPlan(
    {
      body: {
        name: 'Professional',
        description: 'Paket profesional',
        isFree: false,
        price: 250000,
        durationValue: 3,
        durationUnit: 'MONTH',
        maxActiveEvents: 10,
        maxTicketsPerEvent: 500,
        maxStaffPerEvent: 15,
        features: { has_advanced_reports: true },
      },
      user: { id: 'admin-1', role: 'admin' },
    },
    res,
    (error) => { capturedError = error; }
  );

  assert.equal(capturedError, undefined);
  assert.equal(res.statusCode, 201);
  assert.equal(res.body.plan.price, 250000);
  assert.equal(res.body.plan.duration_value, 3);
  assert.equal(res.body.plan.duration_unit, 'month');
  assert.equal(insertedPlan.max_tickets_per_event, 500);
  assert.ok(statements.some((statement) =>
    statement.sql.startsWith('INSERT INTO plan_features')
      && statement.params[1] === 'has_advanced_reports'
      && statement.params[2] === 'true'
  ));
});

test('paket berbasis kuota wajib menyertakan jumlah event dan mengabaikan durasi', () => {
  const errors = validatePlanPayload({
    name: 'Event Pro',
    isFree: false,
    price: 100000,
    maxTicketsPerEvent: 500,
    billingMode: 'EVENT_QUOTA',
    eventsQuota: 10,
    // Data durasi yang tidak relevan tidak boleh menyebabkan konflik.
    durationValue: 0,
    durationUnit: 'DECADE',
  });
  assert.deepEqual(errors, []);

  const missingQuota = validatePlanPayload({
    name: 'Event Pro',
    isFree: false,
    price: 100000,
    maxTicketsPerEvent: 500,
    billingMode: 'EVENT_QUOTA',
  });
  assert.ok(missingQuota.some((error) => error.includes('Jumlah maksimal event')));

  const zeroQuota = validatePlanPayload({
    name: 'Event Pro',
    isFree: false,
    price: 100000,
    billingMode: 'EVENT_QUOTA',
    eventsQuota: 0,
  });
  assert.ok(zeroQuota.some((error) => error.includes('lebih dari 0')));
});

test('paket durasi menolak kuota event, jenis paket tidak valid, dan gratis di atas 100 event', () => {
  const wrongQuota = validatePlanPayload({
    name: 'Premium',
    isFree: false,
    price: 150000,
    billingMode: 'DURATION',
    eventsQuota: 25,
  });
  assert.ok(wrongQuota.some((error) => error.includes('hanya berlaku')));

  const invalidMode = validatePlanPayload({
    name: 'Premium',
    isFree: false,
    price: 150000,
    billingMode: 'UNLIMITED',
  });
  assert.ok(invalidMode.some((error) => error.includes('DURATION atau EVENT_QUOTA')));

  const freeTooLarge = validatePlanPayload({
    name: 'Gratis',
    isFree: true,
    price: 0,
    billingMode: 'EVENT_QUOTA',
    eventsQuota: 101,
  });
  assert.ok(freeTooLarge.some((error) => error.includes('100 event')));
});

test('DTO paket mengirim jenis paket dan kuota event', () => {
  const quotaPlan = toPlanDto({
    id: 'plan-quota',
    name: 'Event Pro',
    description: 'Paket kuota',
    status: 'ACTIVE',
    is_free: false,
    price: '100000.00',
    billing_mode: 'EVENT_QUOTA',
    events_quota: 10,
    duration_value: 1,
    duration_unit: 'MONTH',
    max_tickets_per_event: 500,
  });

  assert.equal(quotaPlan.billing_mode, 'event_quota');
  assert.equal(quotaPlan.events_quota, 10);

  const legacyPlan = toPlanDto({
    id: 'plan-legacy',
    name: 'Professional',
    description: 'Paket lama',
    status: 'ACTIVE',
    is_free: false,
    price: '250000.00',
    duration_value: 3,
    duration_unit: 'MONTH',
    max_tickets_per_event: 500,
  });

  assert.equal(legacyPlan.billing_mode, 'duration');
  assert.equal(legacyPlan.events_quota, null);
});

test('paket gratis selalu memakai mekanisme kuota 100 event', () => {
  // Paket gratis tanpa konfigurasi mekanisme tetap valid (mekanisme dipaksa kuota).
  const errors = validatePlanPayload({
    name: 'Gratis',
    isFree: true,
    price: 0,
    maxTicketsPerEvent: 100,
  });
  assert.deepEqual(errors, []);

  // Paket gratis boleh menetapkan kuota lebih kecil, tetapi tidak lebih dari 100.
  const smallQuota = validatePlanPayload({
    name: 'Gratis',
    isFree: true,
    price: 0,
    maxTicketsPerEvent: 100,
    billingMode: 'EVENT_QUOTA',
    eventsQuota: 25,
  });
  assert.deepEqual(smallQuota, []);
});

test('createPlan menyimpan paket gratis sebagai kuota event 100', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  let insertedParams;

  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) {
      return { rows: schemaCapabilityRows(true) };
    }
    return { rows: [] };
  };
  resetSchemaCapabilitiesCache();
  db.pool.connect = async () => ({
    async query(sql, params = []) {
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') return { rows: [] };
      if (sql.startsWith('INSERT INTO plans')) {
        insertedParams = params;
        return {
          rows: [{
            id: 'plan-free-created',
            name: params[0],
            description: params[1],
            status: params[2],
            is_free: params[3],
            price: params[4],
            duration_value: params[5],
            duration_unit: params[6],
            price_monthly: params[7],
            price_yearly: params[8],
            max_active_events: params[9],
            max_tickets_per_event: params[10],
            max_staff_per_event: params[11],
            billing_mode: params[12],
            events_quota: params[13],
          }],
        };
      }
      return { rows: [] };
    },
    release() {},
  });
  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
    resetSchemaCapabilitiesCache();
  });

  const res = {
    statusCode: 200,
    status(code) { this.statusCode = code; return this; },
    json(payload) { this.body = payload; return this; },
  };
  let capturedError;
  await createPlan(
    {
      body: {
        name: 'Starter Gratis',
        description: 'Paket gratis',
        isFree: true,
        price: 0,
        maxTicketsPerEvent: 100,
        maxStaffPerEvent: 2,
        features: { has_export_attendees: false },
      },
      user: { id: 'admin-1', role: 'admin' },
    },
    res,
    (error) => { capturedError = error; }
  );

  assert.equal(capturedError, undefined);
  assert.equal(res.statusCode, 201);
  assert.equal(insertedParams[12], 'EVENT_QUOTA');
  assert.equal(insertedParams[13], 100);
  assert.equal(res.body.plan.billing_mode, 'event_quota');
  assert.equal(res.body.plan.events_quota, 100);
});

