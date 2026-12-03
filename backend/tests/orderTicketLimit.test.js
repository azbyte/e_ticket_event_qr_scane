const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const { createOrder } = require('../src/controllers/orderController');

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

test('createOrder menolak registrasi ketika event mencapai limit paket aktif', async (t) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;

  db.pool.query = async (sql) => {
    if (sql.includes('attendee_fields')) {
      return { rows: [{ id: 'event-1', attendee_fields: null }] };
    }
    if (sql.includes('idempotency_key')) return { rows: [] };
    throw new Error(`Unexpected pool SQL in test: ${sql}`);
  };
  db.pool.connect = async () => ({
    async query(sql) {
      if (sql === 'BEGIN' || sql === 'ROLLBACK' || sql === 'COMMIT') {
        return { rows: [] };
      }
      if (sql.includes('FROM events') && sql.includes('FOR UPDATE')) {
        return { rows: [{ created_by: 'organizer-1' }] };
      }
      if (sql.includes('expire_event_order_reservations')) {
        return { rows: [] };
      }
      if (sql.includes('FROM event_orders WHERE idempotency_key')) {
        return { rows: [] };
      }
      if (sql.includes('FROM subscriptions s')) {
        return { rows: [{ is_free: false, max_tickets_per_event: 500 }] };
      }
      if (sql.includes('SUM(sold + held)')) {
        return { rows: [{ total: '500' }] };
      }
      throw new Error(`Unexpected client SQL in test: ${sql}`);
    },
    release() {},
  });
  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  const eventId = '11111111-1111-4111-8111-111111111111';
  const ticketTypeId = '22222222-2222-4222-8222-222222222222';
  const res = response();
  let capturedError;
  await createOrder(
    {
      body: {
        event_id: eventId,
        items: { [ticketTypeId]: 1 },
        attendees: [{
          ticket_type_id: ticketTypeId,
          name: 'Peserta Uji',
          email: 'uji@example.test',
        }],
      },
      get: () => 'idempotency-key-test-001',
      user: null,
    },
    res,
    (error) => { capturedError = error; }
  );

  assert.equal(res.statusCode, 409, capturedError?.message);
  assert.match(capturedError.message, /batas tiket paket \(500\)/);
});
