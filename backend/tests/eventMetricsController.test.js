const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const { getEventSummaries } = require('../src/controllers/eventMetricsController');

test('organizer event summaries use one owner-scoped aggregate query', async (t) => {
  const originalQuery = db.pool.query;
  let queryCount = 0;
  let statement = '';
  let params = [];
  db.pool.query = async (sql, queryParams) => {
    queryCount += 1;
    statement = sql;
    params = queryParams;
    return {
      rows: [
        {
          id: 'event-1',
          status: 'PUBLISHED',
          tickets_sold: '3',
          tickets_remaining: '4',
          gross_sales: '15000.00',
          pending_orders: '2',
          participants: '3',
          checked_in: '1',
        },
        {
          id: 'event-2',
          status: 'DRAFT',
          tickets_sold: '0',
          tickets_remaining: '0',
          gross_sales: '0',
          pending_orders: '0',
          participants: '0',
          checked_in: '0',
        },
      ],
    };
  };
  t.after(() => {
    db.pool.query = originalQuery;
  });

  const response = {
    body: null,
    json(body) {
      this.body = body;
      return this;
    },
  };
  await getEventSummaries(
    { user: { id: 'organizer-1' } },
    response,
    (error) => {
      throw error;
    }
  );

  assert.equal(queryCount, 1);
  assert.deepEqual(params, ['organizer-1']);
  assert.match(statement, /WHERE created_by = \$1/);
  assert.match(statement, /JOIN owned_events/);
  assert.deepEqual(response.body, {
    success: true,
    summaries: [
      {
        event_id: 'event-1',
        status: 'published',
        tickets_sold: 3,
        tickets_remaining: 4,
        gross_sales: 15000,
        pending_orders: 2,
        participants: 3,
        checked_in: 1,
      },
      {
        event_id: 'event-2',
        status: 'draft',
        tickets_sold: 0,
        tickets_remaining: 0,
        gross_sales: 0,
        pending_orders: 0,
        participants: 0,
        checked_in: 0,
      },
    ],
  });
});
