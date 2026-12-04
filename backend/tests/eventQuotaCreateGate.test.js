const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const { createEvent } = require('../src/controllers/eventController');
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

const stubEventCategory = (originalQuery, t) => {
  resetSchemaCapabilitiesCache();
  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) {
      return { rows: schemaCapabilityRows(true) };
    }
    if (sql.includes('FROM event_categories')) {
      return { rows: [{ id: 'cat-1', name: 'Seminar' }] };
    }
    return { rows: [] };
  };
  t.after(() => {
    db.pool.query = originalQuery;
    resetSchemaCapabilitiesCache();
  });
};

test('createEvent menolak pembuatan event ketika kuota paket habis tanpa menulis baris event', async (t) => {
  const originalQuery = db.pool.query;
  const originalConnect = db.pool.connect;
  stubEventCategory(originalQuery, t);

  const transactionStatements = [];
  db.pool.connect = async () => ({
    async query(sql, params = []) {
      transactionStatements.push(sql);
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.includes('pl.billing_mode')) {
        assert.match(sql, /FOR UPDATE OF s/);
        return {
          rows: [{
            subscription_id: 'sub-quota-1',
            organizer_id: 'org-1',
            plan_id: 'plan-quota',
            plan_name: 'Event Pro',
            is_free: false,
            billing_mode: 'EVENT_QUOTA',
            events_quota: 5,
            events_used: 5,
            ends_at: '2199-01-01T00:00:00.000Z',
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

  assert.ok(capturedError, 'error harus diteruskan ke middleware');
  assert.equal(capturedError.statusCode, 409);
  assert.equal(capturedError.code, 'EVENT_QUOTA_EXHAUSTED');
  assert.ok(!transactionStatements.some((sql) => sql.includes('INSERT INTO events')));
  assert.ok(transactionStatements.includes('ROLLBACK'));
  assert.equal(res.body, null);
});

test('createEvent mencatat satu pemakaian kuota di transaksi yang sama saat kuota masih tersedia', async (t) => {
  const originalQuery = db.pool.query;
  const originalConnect = db.pool.connect;
  stubEventCategory(originalQuery, t);

  const transactionStatements = [];
  db.pool.connect = async () => ({
    async query(sql, params = []) {
      transactionStatements.push({ sql, params });
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.includes('pl.billing_mode')) {
        return {
          rows: [{
            subscription_id: 'sub-quota-1',
            organizer_id: 'org-1',
            plan_id: 'plan-quota',
            plan_name: 'Event Pro',
            is_free: false,
            billing_mode: 'EVENT_QUOTA',
            events_quota: 5,
            events_used: 1,
            ends_at: '2199-01-01T00:00:00.000Z',
          }],
        };
      }
      if (sql.includes('INSERT INTO events')) {
        return {
          rows: [{
            id: 'evt-new',
            title: params[0],
            status: 'DRAFT',
            created_by: 'org-1',
            event_date: params[3],
            event_format: params[6],
          }],
        };
      }
      if (sql.includes('events_used = events_used + 1')) {
        return { rows: [{ events_used: 2 }] };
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

  assert.equal(capturedError, undefined);
  assert.equal(res.statusCode, 201);
  const insertIndex = transactionStatements.findIndex((entry) => entry.sql.includes('INSERT INTO events'));
  const consumeIndex = transactionStatements.findIndex((entry) => entry.sql.includes('events_used = events_used + 1'));
  assert.ok(insertIndex >= 0, 'baris event harus dibuat');
  assert.ok(consumeIndex > insertIndex, 'pemakaian kuota dicatat setelah baris event dibuat');
  assert.ok(transactionStatements.some((entry) => entry.sql === 'COMMIT'));
  assert.equal(res.body.event_quota.billing_mode, 'event_quota');
  assert.equal(res.body.event_quota.events_quota, 5);
  assert.equal(res.body.event_quota.events_used, 2);
  assert.equal(res.body.event_quota.events_remaining, 3);
});
