/**
 * Diagnostik read-only modul langganan:
 *  1. memastikan kolom jenis paket sudah ada pada database yang dikonfigurasi;
 *  2. menjalankan query entitlement yang dipakai backend (SELECT saja) untuk
 *     membuktikan tidak ada `42703 undefined_column` sebelum/sesudah migration.
 *
 * Tidak menulis apa pun ke database.
 *
 * Jalankan: node scripts/diagnose-subscription-columns.js
 */
const path = require('node:path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

const { pool } = require('../src/config/db');
const { getSchemaCapabilities } = require('../src/services/schemaCapabilities');
const { loadActiveSubscription, getEventQuotaState } = require('../src/services/planEntitlements');

const REQUIRED = [
  ['plans', 'billing_mode'],
  ['plans', 'events_quota'],
  ['subscriptions', 'events_used'],
];

// UUID acak: tidak menunjuk Organizer mana pun sehingga hasilnya kosong.
const PROBE_ORGANIZER_ID = '00000000-0000-0000-0000-000000000000';

(async () => {
  let exitCode = 0;
  try {
    const { rows } = await pool.query(
      `SELECT table_name, column_name
       FROM information_schema.columns
       WHERE table_schema = 'public'
         AND table_name = ANY($1::text[])`,
      [['plans', 'subscriptions']]
    );
    const found = new Set(rows.map((r) => `${r.table_name}.${r.column_name}`));
    let missing = 0;
    for (const [table, column] of REQUIRED) {
      const key = `${table}.${column}`;
      const ok = found.has(key);
      if (!ok) missing += 1;
      console.log(`${ok ? 'ADA    ' : 'HILANG '} ${key}`);
    }
    console.log(`missing=${missing}`);

    const capabilities = await getSchemaCapabilities();
    console.log(`kuota_event_aktif=${capabilities.eventQuota}`);

    // Query entitlement yang dipakai createEvent (SELECT + COUNT, read-only).
    const active = await loadActiveSubscription(PROBE_ORGANIZER_ID);
    console.log(`smoke_load_active_subscription=OK rows=${active ? 1 : 0}`);
    const quota = await getEventQuotaState(PROBE_ORGANIZER_ID);
    console.log(
      `smoke_event_quota_state=OK billing_mode=${quota.billing_mode} `
      + `quota=${quota.events_quota} used=${quota.events_used}`
    );
  } catch (error) {
    exitCode = 1;
    console.log(`gagal=${error.code || ''} ${error.message}`);
  } finally {
    await pool.end();
    process.exitCode = exitCode;
  }
})();
