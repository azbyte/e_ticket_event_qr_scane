const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const {
  updateAdminSubscriptionStatus,
  extendAdminSubscription,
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

const stubSubscriptionPool = (t, subscriptionRow) => {
  const originalConnect = db.pool.connect;
  const originalQuery = db.pool.query;
  const txQueries = [];
  const auditAndNotifyQueries = [];

  db.pool.connect = async () => ({
    async query(sql, params = []) {
      txQueries.push({ sql, params });
      if (sql === 'BEGIN' || sql === 'COMMIT' || sql === 'ROLLBACK') {
        return { rows: [] };
      }
      if (sql.startsWith('SELECT * FROM subscriptions WHERE id = $1 FOR UPDATE')) {
        return { rows: subscriptionRow ? [subscriptionRow] : [] };
      }
      if (sql.startsWith('UPDATE subscriptions')) {
        if (sql.includes('ends_at = $1')) {
          return {
            rows: [
              {
                ...subscriptionRow,
                status: 'ACTIVE',
                ends_at: params[0],
                updated_at: '2026-12-03T10:00:00.000Z',
              },
            ],
          };
        }
        return {
          rows: [
            {
              ...subscriptionRow,
              status: params[0],
              auto_renew: params[0] === 'SUSPENDED' ? false : subscriptionRow.auto_renew,
              updated_at: '2026-12-03T10:00:00.000Z',
            },
          ],
        };
      }
      return { rows: [] };
    },
    release() {},
  });

  db.pool.query = async (sql, params = []) => {
    auditAndNotifyQueries.push({ sql, params });
    if (sql.startsWith('INSERT INTO audit_logs')) {
      return { rows: [{ id: 'audit-1' }] };
    }
    if (sql.startsWith('INSERT INTO notifications')) {
      return { rows: [{ id: 'notif-1' }] };
    }
    return { rows: [] };
  };

  t.after(() => {
    db.pool.connect = originalConnect;
    db.pool.query = originalQuery;
  });

  return { txQueries, auditAndNotifyQueries };
};

test('updateAdminSubscriptionStatus menangguhkan langganan aktif beserta history dan audit log', async (t) => {
  const activeRow = {
    id: 'sub-1',
    organizer_id: 'org-1',
    plan_id: 'plan-pro',
    status: 'ACTIVE',
    billing_interval: 'MONTHLY',
    starts_at: '2026-11-01T00:00:00.000Z',
    ends_at: '2026-12-20T00:00:00.000Z',
    auto_renew: true,
  };
  const { txQueries, auditAndNotifyQueries } = stubSubscriptionPool(t, activeRow);

  const response = createResponse();
  await updateAdminSubscriptionStatus(
    {
      params: { id: 'sub-1' },
      body: { status: 'SUSPENDED', reason: 'Menunggu verifikasi pembayaran' },
      user: { id: 'admin-1', name: 'Super Admin', role: 'admin' },
    },
    response,
    (error) => {
      if (error) throw error;
    }
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.success, true);
  assert.equal(response.body.subscription.status, 'suspended');
  assert.equal(response.body.subscription.auto_renew, false);
  assert.ok(txQueries.some((q) => q.sql.includes('INSERT INTO subscription_history')));
  assert.ok(
    auditAndNotifyQueries.some(
      (q) => q.sql.includes('INSERT INTO audit_logs') && q.params[3] === 'SUBSCRIPTION_SUSPENDED'
    )
  );
  assert.ok(auditAndNotifyQueries.some((q) => q.sql.includes('INSERT INTO notifications')));
});

test('updateAdminSubscriptionStatus mengaktifkan kembali langganan yang ditangguhkan', async (t) => {
  const suspendedRow = {
    id: 'sub-2',
    organizer_id: 'org-2',
    plan_id: 'plan-pro',
    status: 'SUSPENDED',
    billing_interval: 'MONTHLY',
    starts_at: '2026-11-01T00:00:00.000Z',
    ends_at: '2026-12-20T00:00:00.000Z',
    auto_renew: false,
  };
  const { auditAndNotifyQueries } = stubSubscriptionPool(t, suspendedRow);

  const response = createResponse();
  await updateAdminSubscriptionStatus(
    {
      params: { id: 'sub-2' },
      body: { status: 'ACTIVE' },
      user: { id: 'admin-1', name: 'Super Admin', role: 'admin' },
    },
    response,
    (error) => {
      if (error) throw error;
    }
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.subscription.status, 'active');
  assert.ok(
    auditAndNotifyQueries.some(
      (q) => q.sql.includes('INSERT INTO audit_logs') && q.params[3] === 'SUBSCRIPTION_ACTIVATED'
    )
  );
});

test('updateAdminSubscriptionStatus menolak penangguhan tanpa alasan atau status tidak sah', async (t) => {
  stubSubscriptionPool(t, null);

  for (const body of [
    { status: 'EXPIRED', reason: 'Coba' },
    { status: 'SUSPENDED', reason: '   ' },
  ]) {
    const response = createResponse();
    let captured = null;
    await updateAdminSubscriptionStatus(
      { params: { id: 'sub-1' }, body, user: { id: 'admin-1', role: 'admin' } },
      response,
      (error) => {
        captured = error;
      }
    );
    assert.equal(response.statusCode, 400);
    assert.ok(captured instanceof Error);
  }
});

test('extendAdminSubscription memperpanjang masa aktif dari ends_at untuk langganan aktif', async (t) => {
  const futureEnd = new Date(Date.now() + 10 * 86400000).toISOString();
  const activeRow = {
    id: 'sub-3',
    organizer_id: 'org-3',
    plan_id: 'plan-pro',
    status: 'ACTIVE',
    billing_interval: 'MONTHLY',
    starts_at: '2026-11-01T00:00:00.000Z',
    ends_at: futureEnd,
    auto_renew: true,
  };
  const { txQueries, auditAndNotifyQueries } = stubSubscriptionPool(t, activeRow);

  const response = createResponse();
  await extendAdminSubscription(
    {
      params: { id: 'sub-3' },
      body: { days: 7, reason: 'Kompensasi gangguan sistem' },
      user: { id: 'admin-1', name: 'Super Admin', role: 'admin' },
    },
    response,
    (error) => {
      if (error) throw error;
    }
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.subscription.status, 'active');
  const diffDays = Math.round(
    (new Date(response.body.subscription.ends_at).getTime() - new Date(futureEnd).getTime()) /
      86400000
  );
  assert.equal(diffDays, 7);
  assert.ok(txQueries.some((q) => q.sql.includes('INSERT INTO subscription_history')));
  assert.ok(
    auditAndNotifyQueries.some(
      (q) => q.sql.includes('INSERT INTO audit_logs') && q.params[3] === 'SUBSCRIPTION_EXTENDED'
    )
  );
});

test('extendAdminSubscription menolak hari invalid dan langganan berstatus SUSPENDED', async (t) => {
  const suspendedRow = {
    id: 'sub-4',
    organizer_id: 'org-4',
    plan_id: 'plan-pro',
    status: 'SUSPENDED',
    ends_at: '2026-12-20T00:00:00.000Z',
  };
  stubSubscriptionPool(t, suspendedRow);

  const badDaysRes = createResponse();
  let badDaysErr = null;
  await extendAdminSubscription(
    {
      params: { id: 'sub-4' },
      body: { days: 0, reason: 'Uji' },
      user: { id: 'admin-1', role: 'admin' },
    },
    badDaysRes,
    (err) => {
      badDaysErr = err;
    }
  );
  assert.equal(badDaysRes.statusCode, 400);
  assert.ok(badDaysErr instanceof Error);

  const suspendedRes = createResponse();
  let suspendedErr = null;
  await extendAdminSubscription(
    {
      params: { id: 'sub-4' },
      body: { days: 7, reason: 'Kompensasi' },
      user: { id: 'admin-1', role: 'admin' },
    },
    suspendedRes,
    (err) => {
      suspendedErr = err;
    }
  );
  assert.equal(suspendedErr.statusCode, 409);
});
