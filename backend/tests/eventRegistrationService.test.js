const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const registrations = require('../src/services/eventRegistrationService');

test('attendee listing retains rows across payment states and exposes payment times', async (t) => {
  const originalQuery = db.pool.query;
  let attendeeQuery = '';
  db.pool.query = async (sql) => {
    if (sql.includes('COUNT(*)::int AS paid_types')) {
      return { rows: [{ paid_types: 1 }] };
    }
    attendeeQuery = sql;
    return {
      rows: [
        {
          registration_sequence: '1',
          order_number: 'ORD-1',
          attendee_name: 'Ayu',
          attendee_email: 'ayu@example.com',
          attendee_created_at: '2026-11-20T02:55:00.000Z',
          payment_status: 'PAID',
          payment_started_at: '2026-11-20T03:00:00.000Z',
          paid_at: '2026-11-20T03:30:00.000Z',
        },
        {
          registration_sequence: '2',
          order_number: 'ORD-2',
          attendee_name: 'Bima',
          attendee_email: 'bima@example.com',
          attendee_created_at: '2026-11-20T04:00:00.000Z',
          payment_status: 'PENDING',
          payment_started_at: '2026-11-20T04:05:00.000Z',
          paid_at: null,
        },
        {
          registration_sequence: '3',
          order_number: 'ORD-3',
          attendee_name: 'Citra',
          attendee_email: 'citra@example.com',
          attendee_created_at: '2026-11-20T05:00:00.000Z',
          payment_status: 'EXPIRED',
          payment_started_at: '2026-11-20T05:05:00.000Z',
          paid_at: null,
        },
      ],
    };
  };
  t.after(() => {
    db.pool.query = originalQuery;
  });

  const result = await registrations.listRegisteredAttendees('event-1', {
    order: 'registration',
  });

  assert.deepEqual(
    result.attendees.map((attendee) => attendee.payment_status),
    ['PAID', 'PENDING', 'EXPIRED']
  );
  assert.deepEqual(
    result.attendees.map((attendee) => attendee.registration_sequence),
    [1, 2, 3]
  );
  assert.equal(
    result.attendees[1].payment_started_at,
    '2026-11-20T04:05:00.000Z'
  );
  assert.equal(result.attendees[1].paid_at, null);
  assert.match(attendeeQuery, /ROW_NUMBER\(\) OVER/);
  assert.match(
    attendeeQuery,
    /ORDER BY eo\.created_at ASC, a\.created_at ASC, eo\.id ASC, a\.id ASC/
  );
  assert.match(attendeeQuery, /registered\.registration_sequence ASC/);
  assert.match(attendeeQuery, /op\.created_at\s+AS payment_started_at/);
  assert.doesNotMatch(attendeeQuery, /successClause|PENDING_PAYMENT/);
});
