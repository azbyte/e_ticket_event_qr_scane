const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const {
  FREE_TICKET_LIMIT,
  getTicketLimitForOrganizer,
  ticketQuotaAfterChange,
} = require('../src/services/planEntitlements');

test('batas tiket memakai 100 untuk gratis/tidak ada paket dan nilai konfigurasi untuk paket aktif', async (t) => {
  const originalQuery = db.pool.query;
  let activePlan = null;
  db.pool.query = async (sql, params) => {
    assert.match(sql, /s\.status = 'ACTIVE'/);
    assert.deepEqual(params, ['organizer-1']);
    return { rows: activePlan ? [activePlan] : [] };
  };
  t.after(() => { db.pool.query = originalQuery; });

  assert.equal(await getTicketLimitForOrganizer('organizer-1'), FREE_TICKET_LIMIT);
  activePlan = { is_free: true, max_tickets_per_event: 500 };
  assert.equal(await getTicketLimitForOrganizer('organizer-1'), FREE_TICKET_LIMIT);
  activePlan = { is_free: false, max_tickets_per_event: 500 };
  assert.equal(await getTicketLimitForOrganizer('organizer-1'), 500);
});

test('perubahan kuota kategori menghitung total kuota event sebelum disimpan', () => {
  assert.equal(ticketQuotaAfterChange(400, 200, 300), 500);
  assert.equal(ticketQuotaAfterChange(400, 200, 301), 501);
});
