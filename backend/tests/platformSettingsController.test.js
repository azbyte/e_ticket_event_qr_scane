const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const { updatePlatformSetting } = require('../src/controllers/platformSettingsController');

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

for (const deprecatedKey of ['ticket_commission_rate', 'fixed_service_fee']) {
  test(`updatePlatformSetting menolak perubahan ${deprecatedKey} karena biaya admin ditentukan sistem`, async () => {
    const response = createResponse();
    let capturedError = null;

    await updatePlatformSetting(
      {
        params: { key: deprecatedKey },
        body: { value: 5, reason: 'Uji perubahan tarif' },
        user: { id: 'admin-1', name: 'Admin', role: 'admin' },
      },
      response,
      (error) => {
        capturedError = error;
      }
    );

    assert.equal(response.statusCode, 400);
    assert.ok(capturedError instanceof Error);
    assert.match(capturedError.message, /10%/);
  });
}

test('updatePlatformSetting tetap mengizinkan pengaturan non-tarif seperti order_payment_timeout_minutes', async (t) => {
  const originalQuery = db.pool.query;
  const queries = [];
  db.pool.query = async (sql, params) => {
    queries.push({ sql, params });
    if (sql.startsWith('SELECT key, value FROM platform_settings')) {
      return { rows: [{ key: 'order_payment_timeout_minutes', value: 120 }] };
    }
    if (sql.startsWith('INSERT INTO platform_settings')) {
      return {
        rows: [{ key: 'order_payment_timeout_minutes', value: 90, updated_at: '2026-12-03T08:00:00.000Z' }],
      };
    }
    return { rows: [] };
  };
  t.after(() => {
    db.pool.query = originalQuery;
  });

  const response = createResponse();
  await updatePlatformSetting(
    {
      params: { key: 'order_payment_timeout_minutes' },
      body: { value: 90 },
      user: { id: 'admin-1', name: 'Admin', role: 'admin' },
    },
    response,
    (error) => {
      if (error) throw error;
    }
  );

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.success, true);
  assert.equal(response.body.setting.key, 'order_payment_timeout_minutes');
  assert.equal(response.body.setting.value, 90);
  assert.ok(queries.some((entry) => entry.sql.includes('INSERT INTO platform_settings')));
});
