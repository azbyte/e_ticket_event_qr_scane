const { query } = require('../config/db');
const logger = require('../utils/logger');

/**
 * Deteksi kapabilitas schema untuk fitur jenis paket langganan.
 *
 * Migration `20261204000100_plan_billing_modes` menambah kolom
 * `plans.billing_mode`, `plans.events_quota`, dan `subscriptions.events_used`.
 * Bila migration belum diterapkan pada database yang dipakai, query yang
 * menyebut kolom tersebut gagal (`42703 undefined_column`) dan seluruh alur
 * (termasuk pembuatan event) ikut gagal.
 *
 * Modul ini mendeteksi sekali per proses, lalu dipakai controller untuk memilih
 * SQL yang aman. Saat kolom belum ada, sistem kembali ke perilaku sebelum fitur
 * ini: semua paket dianggap berbasis durasi dan kuota event tidak ditegakkan.
 * Setelah migration diterapkan, fitur kuota otomatis aktif tanpa perubahan kode.
 */

const REQUIRED_COLUMNS = Object.freeze([
  'billing_mode',
  'events_quota',
  'events_used',
]);

const UNSUPPORTED = Object.freeze({
  planBillingMode: false,
  planEventsQuota: false,
  subscriptionEventsUsed: false,
  eventQuota: false,
});

let cachedPromise = null;

const detect = async () => {
  try {
    const rows = await query(
      `SELECT table_name, column_name
       FROM information_schema.columns
       WHERE table_schema = 'public'
         AND table_name = ANY($1::text[])
         AND column_name = ANY($2::text[])`,
      [['plans', 'subscriptions'], REQUIRED_COLUMNS]
    );
    const found = new Set(rows.map((row) => `${row.table_name}.${row.column_name}`));
    const capabilities = {
      planBillingMode: found.has('plans.billing_mode'),
      planEventsQuota: found.has('plans.events_quota'),
      subscriptionEventsUsed: found.has('subscriptions.events_used'),
      eventQuota: false,
    };
    capabilities.eventQuota = capabilities.planBillingMode
      && capabilities.planEventsQuota
      && capabilities.subscriptionEventsUsed;
    if (!capabilities.eventQuota) {
      logger.warn('subscription_schema_incomplete', {
        message: 'Kolom jenis paket langganan belum ada; jalankan migration '
          + '20261204000100_plan_billing_modes. Fitur kuota event dinonaktifkan '
          + 'sementara dan pembuatan event memakai perilaku lama.',
        found: [...found],
      });
    }
    return capabilities;
  } catch (error) {
    // Deteksi gagal (mis. izin information_schema): pakai perilaku lama agar
    // pembuatan event tidak ikut gagal.
    logger.warn('subscription_schema_detection_failed', { error: error.message });
    return { ...UNSUPPORTED };
  }
};

/**
 * @returns {Promise<{planBillingMode: boolean, planEventsQuota: boolean,
 *   subscriptionEventsUsed: boolean, eventQuota: boolean}>}
 */
const getSchemaCapabilities = () => {
  if (!cachedPromise) cachedPromise = detect();
  return cachedPromise;
};

/** Hanya untuk pengujian: memaksa deteksi ulang pada pemanggilan berikutnya. */
const resetSchemaCapabilitiesCache = () => {
  cachedPromise = null;
};

module.exports = {
  REQUIRED_COLUMNS,
  getSchemaCapabilities,
  resetSchemaCapabilitiesCache,
};
