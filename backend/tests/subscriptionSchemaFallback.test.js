/**
 * Regresi: database yang belum dimigrasikan (kolom `plans.billing_mode`,
 * `plans.events_quota`, `subscriptions.events_used` belum ada) tidak boleh
 * membuat alur inti gagal.
 *
 * Kasus nyata yang dijaga: Organizer gagal menyimpan draf event karena query
 * gate kuota menyebut kolom yang belum ada (`42703 undefined_column`) dan
 * middleware mengubahnya menjadi 500 Internal Server Error.
 */
const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const { createEvent } = require('../src/controllers/eventController');
const { createPlan } = require('../src/controllers/planController');
const { getSchemaCapabilities } = require('../src/services/schemaCapabilities');
const {
  isSchemaCapabilityQuery,
  schemaCapabilityRows,
  resetSchemaCapabilitiesCache,
} = require('./helpers/schemaCapabilitiesStub');

const createResponse = () => ({
  statusCode: 200,
  body: null,
  status(code) { this.statusCode = code; return this; },
  json(payload) { this.body = payload; return this; },
});

const validEventBody = () => ({
  title: 'Seminar Teknologi 2027',
  event_date: '2027-02-01T09:00:00.000Z',
  end_date_time: '2027-02-01T12:00:00.000Z',
  event_format: 'OFFLINE',
  location: 'Auditorium Kampus',
  organizer_name: 'Himpunan Mahasiswa',
  contact_info: '081234567890',
  category: 'Seminar',
});

const stubLegacySchema = (t, { eventCount = 0 } = {}) => {
  const originalQuery = db.pool.query;
  resetSchemaCapabilitiesCache();
  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) return { rows: schemaCapabilityRows(false) };
    if (sql.includes('FROM event_categories')) {
      return { rows: [{ id: 'cat-1', name: 'Seminar' }] };
    }
    if (sql.includes('COUNT(*)::integer AS total FROM events')) {
      return { rows: [{ total: eventCount }] };
    }
    return { rows: [] };
  };
  t.after(() => {
    db.pool.query = originalQuery;
    resetSchemaCapabilitiesCache();
  });
};


test('deteksi schema: kuota event hanya aktif bila ketiga kolom tersedia', async (t) => {
  const originalQuery = db.pool.query;
  t.after(() => {
    db.pool.query = originalQuery;
    resetSchemaCapabilitiesCache();
  });

  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) return { rows: schemaCapabilityRows(false) };
    return { rows: [] };
  };
  resetSchemaCapabilitiesCache();
  assert.equal((await getSchemaCapabilities()).eventQuota, false);

  resetSchemaCapabilitiesCache();
  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) {
      // Hanya sebagian kolom ada → kuota event tetap belum siap.
      return { rows: [{ table_name: 'plans', column_name: 'billing_mode' }] };
    }
    return { rows: [] };
  };
  const partial = await getSchemaCapabilities();
  assert.equal(partial.planBillingMode, true);
  assert.equal(partial.eventQuota, false);

  resetSchemaCapabilitiesCache();
  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) return { rows: schemaCapabilityRows(true) };
    return { rows: [] };
  };
  const full = await getSchemaCapabilities();
  assert.equal(full.eventQuota, true);
});


test('penyimpanan draf event tetap berhasil saat kolom jenis paket belum ada', async (t) => {
  const originalConnect = db.pool.connect;
  stubLegacySchema(t);

  const statements = [];
  db.pool.connect = async () => ({
    async query(sql, params = []) {
      statements.push({ sql, params });
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') return { rows: [] };
      if (sql.includes('FROM subscriptions s')) {
        // Tanpa langganan aktif → tier gratis.
        return { rows: [] };
      }
      if (sql.includes('INSERT INTO events')) {
        return {
          rows: [{
            id: 'evt-draft-1',
            title: params[0],
            status: 'DRAFT',
            created_by: 'org-1',
            event_date: params[3],
            event_format: params[6],
          }],
        };
      }
      return { rows: [] };
    },
    release() {},
  });
  t.after(() => { db.pool.connect = originalConnect; });

  const res = createResponse();
  let capturedError;
  await createEvent(
    { body: validEventBody(), user: { id: 'org-1', role: 'organizer' } },
    res,
    (error) => { capturedError = error; }
  );

  assert.equal(capturedError, undefined, 'tidak boleh ada error 500');
  assert.equal(res.statusCode, 201);
  assert.equal(res.body.success, true);
  assert.equal(res.body.event.id, 'evt-draft-1');

  // Query yang menyebut kolom baru tidak boleh dipakai saat kolom belum ada.
  const subscriptionSelect = statements.find((entry) => entry.sql.includes('FROM subscriptions s'));
  assert.ok(subscriptionSelect, 'langganan tetap dibaca untuk menghitung kuota gratis');
  assert.doesNotMatch(subscriptionSelect.sql, /pl\.billing_mode/);
  assert.doesNotMatch(subscriptionSelect.sql, /s\.events_used/);
  assert.match(subscriptionSelect.sql, /'DURATION' AS billing_mode/);
  assert.ok(!statements.some((entry) => entry.sql.includes('events_used = events_used + 1')));
  assert.ok(statements.some((entry) => entry.sql === 'COMMIT'));
});

test('paket kuota ditolak dengan pesan migration, paket durasi tetap bisa disimpan', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  stubLegacySchema(t);

  const insertStatements = [];
  db.pool.connect = async () => ({
    async query(sql, params = []) {
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') return { rows: [] };
      if (sql.startsWith('INSERT INTO plans')) {
        insertStatements.push({ sql, params });
        return {
          rows: [{
            id: 'plan-new',
            name: params[0],
            description: params[1],
            status: params[2],
            is_free: params[3],
            price: params[4],
            duration_value: params[5],
            duration_unit: params[6],
            max_tickets_per_event: params[10],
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
  });

  // 1. Paket kuota event: harus ditolak jelas, bukan 500.
  const quotaRes = createResponse();
  let quotaError;
  await createPlan(
    {
      body: {
        name: 'Event Pro',
        description: 'Paket kuota',
        isFree: false,
        price: 100000,
        billingMode: 'EVENT_QUOTA',
        eventsQuota: 10,
        maxTicketsPerEvent: 500,
      },
      user: { id: 'admin-1', role: 'admin' },
    },
    quotaRes,
    (error) => { quotaError = error; }
  );
  assert.ok(quotaError, 'error harus diteruskan ke middleware');
  assert.equal(quotaRes.statusCode, 409, 'paket kuota ditolak 409, bukan 500');
  assert.match(quotaError.message, /migration/);
  assert.equal(insertStatements.length, 0, 'tidak ada penulisan saat kolom belum ada');

  // 2. Paket durasi: tetap tersimpan, INSERT tidak menyebut kolom baru.
  const durationRes = createResponse();
  let durationError;
  await createPlan(
    {
      body: {
        name: 'Premium',
        description: 'Paket waktu',
        isFree: false,
        price: 150000,
        billingMode: 'DURATION',
        durationValue: 3,
        durationUnit: 'MONTH',
        maxTicketsPerEvent: 500,
      },
      user: { id: 'admin-1', role: 'admin' },
    },
    durationRes,
    (error) => { durationError = error; }
  );
  assert.equal(durationError, undefined);
  assert.equal(durationRes.statusCode, 201);
  assert.equal(insertStatements.length, 1);
  assert.doesNotMatch(insertStatements[0].sql, /billing_mode/);
  assert.doesNotMatch(insertStatements[0].sql, /events_quota/);
});
