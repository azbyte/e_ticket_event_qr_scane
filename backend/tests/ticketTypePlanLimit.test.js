const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const { createTicketType } = require('../src/controllers/ticketTypeController');

const response = () => ({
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

test('createTicketType menolak kuota yang melebihi paket aktif meski dipanggil langsung lewat API', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  let inserted = false;

  db.pool.query = async () => ({
    rows: [{
      id: 'event-1',
      created_by: 'organizer-1',
      status: 'DRAFT',
      is_public: false,
    }],
  });
  db.pool.connect = async () => ({
    async query(sql) {
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.includes('FROM events') && sql.includes('FOR UPDATE')) {
        return {
          rows: [{ id: 'event-1', created_by: 'organizer-1', status: 'DRAFT' }],
        };
      }
      if (sql.includes('FROM ticket_types WHERE event_id')) {
        return {
          rows: [{ id: 'type-existing', price: 10000, quota: 200 }],
        };
      }
      if (sql.includes('FROM subscriptions s')) {
        return { rows: [{ is_free: false, max_tickets_per_event: 500 }] };
      }
      if (sql.startsWith('INSERT INTO ticket_types')) {
        inserted = true;
        return { rows: [{ id: 'type-new', name: 'Regular', price: 10000, quota: 301 }] };
      }
      throw new Error(`Unexpected SQL in test: ${sql}`);
    },
    release() {},
  });
  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  const res = response();
  let capturedError;
  await createTicketType(
    {
      params: { eventId: 'event-1' },
      user: { id: 'organizer-1', role: 'organizer' },
      body: { name: 'Regular', price: 10000, quota: 301 },
    },
    res,
    (error) => { capturedError = error; }
  );

  assert.equal(res.statusCode, 409);
  assert.match(capturedError.message, /batas paket Anda \(500\)/);
  assert.equal(inserted, false);
});
