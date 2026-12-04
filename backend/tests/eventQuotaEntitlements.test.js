const test = require('node:test');
const assert = require('node:assert/strict');
const db = require('../src/config/db');
const {
  FREE_EVENT_QUOTA,
  QUOTA_PLAN_OPEN_END_YEARS,
  describePlanUsage,
  resolveSubscriptionEnd,
  resolveEventsQuota,
  getEventQuotaState,
  assertEventQuotaAvailable,
  consumeEventQuota,
} = require('../src/services/planEntitlements');
const {
  isSchemaCapabilityQuery,
  schemaCapabilityRows,
  resetSchemaCapabilitiesCache,
} = require('./helpers/schemaCapabilitiesStub');

const quotaPlan = { billing_mode: 'EVENT_QUOTA', events_quota: 10, is_free: false };
const durationPlan = { billing_mode: 'DURATION', duration_value: 3, duration_unit: 'MONTH' };

test('paket durasi tidak memiliki kuota event, paket kuota menghitung sisa kuota', () => {
  const durationUsage = describePlanUsage(durationPlan, 7);
  assert.equal(durationUsage.billing_mode, 'duration');
  assert.equal(durationUsage.events_quota, null);
  assert.equal(durationUsage.events_remaining, null);
  assert.equal(durationUsage.time_unlimited, false);

  const quotaUsage = describePlanUsage(quotaPlan, 4);
  assert.equal(quotaUsage.billing_mode, 'event_quota');
  assert.equal(quotaUsage.events_quota, 10);
  assert.equal(quotaUsage.events_used, 4);
  assert.equal(quotaUsage.events_remaining, 6);
  assert.equal(quotaUsage.time_unlimited, true);

  const exhausted = describePlanUsage(quotaPlan, 12);
  assert.equal(exhausted.events_remaining, 0);
  assert.equal(exhausted.events_used, 12);
});

test('paket gratis selalu dibatasi 100 event dan klaim konfigurasi lebih besar dijepit', () => {
  assert.equal(resolveEventsQuota({ billing_mode: 'EVENT_QUOTA', is_free: true, events_quota: 100 }), 100);
  assert.equal(resolveEventsQuota({ billing_mode: 'EVENT_QUOTA', is_free: true, events_quota: 500 }), 100);
  assert.equal(resolveEventsQuota({ billing_mode: 'EVENT_QUOTA', is_free: true }), FREE_EVENT_QUOTA);
  assert.equal(resolveEventsQuota(quotaPlan), 10);
  assert.equal(resolveEventsQuota(durationPlan), 0);

  // Data lama: paket gratis yang kolomnya masih DURATION tetap dibatasi kuota.
  const legacyFree = describePlanUsage({ billing_mode: 'DURATION', is_free: true }, 5);
  assert.equal(legacyFree.billing_mode, 'event_quota');
  assert.equal(legacyFree.events_quota, FREE_EVENT_QUOTA);
  assert.equal(legacyFree.events_used, 5);
  assert.equal(legacyFree.events_remaining, FREE_EVENT_QUOTA - 5);
});

test('ends_at paket kuota memakai horizon jauh dan paket durasi memakai durasi paket', () => {
  const start = new Date('2026-12-04T00:00:00.000Z');
  const quotaEnd = resolveSubscriptionEnd(start, quotaPlan);
  assert.equal(quotaEnd.getUTCFullYear(), start.getUTCFullYear() + QUOTA_PLAN_OPEN_END_YEARS);
  assert.ok(quotaEnd > new Date('2100-01-01T00:00:00.000Z'));

  assert.equal(
    resolveSubscriptionEnd(start, durationPlan).toISOString(),
    '2027-03-04T00:00:00.000Z'
  );
  assert.equal(
    resolveSubscriptionEnd(start, { billing_mode: 'DURATION', duration_value: 7, duration_unit: 'DAY' })
      .toISOString(),
    '2026-12-11T00:00:00.000Z'
  );
  assert.equal(
    resolveSubscriptionEnd(start, { billing_mode: 'DURATION', duration_value: 2, duration_unit: 'WEEK' })
      .toISOString(),
    '2026-12-18T00:00:00.000Z'
  );
  assert.equal(
    resolveSubscriptionEnd(start, { billing_mode: 'DURATION', duration_value: 1, duration_unit: 'YEAR' })
      .toISOString(),
    '2027-12-04T00:00:00.000Z'
  );
});

test('tanpa langganan aktif Organizer memakai tier gratis 100 event dari jumlah event yang ada', async (t) => {
  const originalQuery = db.pool.query;
  db.pool.query = async (sql) => {
    if (sql.includes('COUNT(*)::integer AS total FROM events')) {
      return { rows: [{ total: 12 }] };
    }
    return { rows: [] };
  };
  t.after(() => { db.pool.query = originalQuery; });

  const state = await getEventQuotaState('org-1');
  assert.equal(state.billing_mode, 'event_quota');
  assert.equal(state.events_quota, FREE_EVENT_QUOTA);
  assert.equal(state.events_used, 12);
  assert.equal(state.events_remaining, FREE_EVENT_QUOTA - 12);
  assert.equal(state.is_free_tier, true);

  db.pool.query = async (sql) => {
    if (sql.includes('COUNT(*)::integer AS total FROM events')) {
      return { rows: [{ total: FREE_EVENT_QUOTA }] };
    }
    return { rows: [] };
  };
  await assert.rejects(
    () => assertEventQuotaAvailable('org-1'),
    (error) => {
      assert.equal(error.statusCode, 409);
      assert.equal(error.code, 'EVENT_QUOTA_EXHAUSTED');
      return true;
    }
  );
});

test('langganan kuota memakai counter events_used, langganan durasi tidak dibatasi jumlah event', async (t) => {
  const originalQuery = db.pool.query;
  let activeRow = {
    subscription_id: 'sub-1',
    organizer_id: 'org-1',
    plan_id: 'plan-quota',
    plan_name: 'Event Pro',
    is_free: false,
    billing_mode: 'EVENT_QUOTA',
    events_quota: 5,
    events_used: 2,
    ends_at: '2199-01-01T00:00:00.000Z',
  };
  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) {
      return { rows: schemaCapabilityRows(true) };
    }
    if (sql.includes('pl.billing_mode')) {
      assert.match(sql, /\(pl\.billing_mode = 'EVENT_QUOTA' OR s\.ends_at > NOW\(\)\)/);
      return { rows: activeRow ? [activeRow] : [] };
    }
    return { rows: [] };
  };
  resetSchemaCapabilitiesCache();
  t.after(() => {
    db.pool.query = originalQuery;
    resetSchemaCapabilitiesCache();
  });

  const state = await getEventQuotaState('org-1');
  assert.equal(state.events_used, 2);
  assert.equal(state.events_remaining, 3);
  assert.equal(state.unlimited, false);

  activeRow = { ...activeRow, events_used: 5 };
  await assert.rejects(
    () => assertEventQuotaAvailable('org-1'),
    (error) => error.code === 'EVENT_QUOTA_EXHAUSTED'
  );

  activeRow = {
    ...activeRow,
    billing_mode: 'DURATION',
    events_quota: null,
    events_used: 99,
    plan_name: 'Professional',
  };
  const durationState = await getEventQuotaState('org-1');
  assert.equal(durationState.billing_mode, 'duration');
  assert.equal(durationState.unlimited, true);
  await assert.doesNotReject(() => assertEventQuotaAvailable('org-1'));
});


test('tier gratis memakai advisory lock per Organizer agar kuota tidak bocor saat request bersamaan', async () => {
  const statements = [];
  const client = {
    async query(sql, params = []) {
      statements.push({ sql, params });
      if (sql.includes("s.status = 'ACTIVE'")) return { rows: [] };
      if (sql.includes('COUNT(*)::integer AS total FROM events')) {
        return { rows: [{ total: 99 }] };
      }
      return { rows: [] };
    },
  };

  const state = await getEventQuotaState('org-9', client);
  const lockStatement = statements.find((entry) =>
    entry.sql.includes('pg_advisory_xact_lock')
  );
  assert.ok(lockStatement, 'advisory lock wajib dipakai untuk tier gratis');
  assert.deepEqual(lockStatement.params, ['event-quota:org-9']);
  assert.equal(state.is_free_tier, true);
  assert.equal(state.events_remaining, 1);
  await assert.doesNotReject(() => assertEventQuotaAvailable('org-9', client));
});

test('consumeEventQuota menaikkan counter sekali secara atomik dan menolak melewati batas', async (t) => {
  const originalQuery = db.pool.query;
  db.pool.query = async (sql) => {
    if (isSchemaCapabilityQuery(sql)) {
      return { rows: schemaCapabilityRows(true) };
    }
    return { rows: [] };
  };
  resetSchemaCapabilitiesCache();
  t.after(() => {
    db.pool.query = originalQuery;
    resetSchemaCapabilitiesCache();
  });

  const statements = [];
  const client = {
    async query(sql, params = []) {
      statements.push({ sql, params });
      if (sql.includes('events_used = events_used + 1')) {
        assert.match(sql, /WHERE id = \$1 AND events_used < \$2/);
        return { rows: [{ events_used: 3 }] };
      }
      return { rows: [] };
    },
  };

  const state = {
    subscription_id: 'sub-1',
    billing_mode: 'event_quota',
    events_quota: 5,
    events_used: 2,
    events_remaining: 3,
    unlimited: false,
  };
  const consumed = await consumeEventQuota(state, client);
  assert.equal(statements.length, 1);
  assert.deepEqual(statements[0].params, ['sub-1', 5]);
  assert.equal(consumed.events_used, 3);
  assert.equal(consumed.events_remaining, 2);

  const raceClient = {
    async query() { return { rows: [] }; },
  };
  await assert.rejects(
    () => consumeEventQuota({ ...state, events_used: 5, events_remaining: 0 }, raceClient),
    (error) => error.code === 'EVENT_QUOTA_EXHAUSTED' && error.statusCode === 409
  );

  // Tier gratis tanpa baris langganan tidak menulis counter apa pun.
  const untouched = await consumeEventQuota(
    { ...state, subscription_id: null, is_free_tier: true },
    { async query() { throw new Error('tidak boleh menulis query'); } }
  );
  assert.equal(untouched.subscription_id, null);
});
