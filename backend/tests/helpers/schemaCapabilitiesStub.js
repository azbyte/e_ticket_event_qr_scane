/**
 * Helper pengujian untuk kapabilitas schema langganan.
 *
 * `getSchemaCapabilities()` membaca `information_schema.columns` sekali per
 * proses. Test yang men-stub `pool.query` harus menjawab query tersebut agar
 * mode kuota event aktif, dan memanggil `resetSchemaCapabilitiesCache()`
 * sebelum/sesudah test agar hasil deteksi tidak bocor antar test.
 */
const { resetSchemaCapabilitiesCache } = require('../../src/services/schemaCapabilities');

const SUPPORTED_COLUMNS = Object.freeze([
  { table_name: 'plans', column_name: 'billing_mode' },
  { table_name: 'plans', column_name: 'events_quota' },
  { table_name: 'subscriptions', column_name: 'events_used' },
]);

const isSchemaCapabilityQuery = (sql) => String(sql).includes('information_schema.columns');

/** Baris hasil deteksi: semua kolom ada (true) atau belum ada (false). */
const schemaCapabilityRows = (supported = true) =>
  supported ? SUPPORTED_COLUMNS.map((row) => ({ ...row })) : [];

module.exports = {
  SUPPORTED_COLUMNS,
  isSchemaCapabilityQuery,
  schemaCapabilityRows,
  resetSchemaCapabilitiesCache,
};
