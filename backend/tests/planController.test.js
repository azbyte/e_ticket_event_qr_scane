const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const {
  validatePlanPayload,
  toPlanDto,
  createPlan,
} = require('../src/controllers/planController');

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
