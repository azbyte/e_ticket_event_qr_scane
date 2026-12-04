/**
 * Pembersihan data aplikasi (destruktif) dengan mode aman.
 *
 * Tujuan: mengosongkan data yang dihasilkan aplikasi (event, tiket, order,
 * peserta, check-in, langganan, notifikasi, log) tetapi MEMPERTAHANKAN data
 * referensi/konfigurasi yang tidak dibuat oleh alur aplikasi:
 *   - akun pengguna (termasuk Admin)
 *   - kategori event
 *   - paket langganan & fitur paket
 *   - pengaturan platform & riwayatnya
 *
 * Pemakaian:
 *   node scripts/cleanup-database.js              # dry-run: hanya laporan
 *   node scripts/cleanup-database.js --apply      # eksekusi (satu transaksi)
 *
 * Pengaman:
 *   - Hanya tabel yang tercantum eksplisit di DELETE_TABLES yang dikosongkan.
 *     Tabel tak dikenal membuat script BERHENTI (tidak menghapus apa pun).
 *   - Urutan hapus mengikuti dependensi foreign key (anak lebih dulu).
 *   - Gagal bila ada tabel KEEP yang mereferensikan tabel DELETE.
 *   - Semua penghapusan dalam satu transaksi: error = rollback penuh.
 *   - Jumlah baris tabel KEEP diverifikasi tidak berubah.
 *   - Tidak mencetak nilai data (hanya nama tabel & jumlah baris).
 */
const path = require('node:path');
require('dotenv').config({ path: path.join(__dirname, '..', '.env') });

const { pool } = require('../src/config/db');

/** Data referensi/konfigurasi yang dipertahankan. */
const KEEP_TABLES = Object.freeze([
  // Akun pengguna (Admin, Organizer, Peserta) — tabel akun aplikasi ini.
  'profiles',
  'organizer_profiles',
  'event_categories',
  'plans',
  'plan_features',
  'platform_settings',
  'platform_setting_history',
  // Daftar token yang sudah di-revoke bersifat keamanan: menghapusnya dapat
  // membuat JWT yang sudah logout berlaku kembali sampai kedaluwarsa alami.
  'revoked_tokens',
]);

/** Data yang dihasilkan aplikasi dan akan dikosongkan. */
const DELETE_TABLES = Object.freeze([
  'ticket_email_deliveries',
  'scan_logs',
  'check_ins',
  'tickets',
  'order_items',
  'order_payments',
  'attendees',
  'event_orders',
  'ticket_types',
  'event_moderations',
  'event_member_permissions',
  'event_members',
  'event_invitation_permissions',
  'event_invitations',
  'event_activity_logs',
  'events',
  'subscription_history',
  'subscription_payments',
  'platform_transactions',
  'subscriptions',
  'support_report_activities',
  'support_reports',
  'notifications',
  'audit_logs',
]);

const APPLY = process.argv.includes('--apply');
/**
 * `--accounts` ikut menghapus akun selain Admin. Tanpa flag ini, akun tidak
 * pernah disentuh. Peran yang dipertahankan: `admin`.
 */
const CLEAN_ACCOUNTS = process.argv.includes('--accounts');
const ACCOUNT_KEEP_ROLE = 'admin';

const quote = (identifier) => `"${String(identifier).replace(/"/g, '""')}"`;

const countRows = async (client, table) => {
  const { rows } = await client.query(`SELECT COUNT(*)::bigint AS total FROM public.${quote(table)}`);
  return Number(rows[0].total);
};

const countAccountsToRemove = async (client) => {
  const { rows } = await client.query(
    `SELECT COUNT(*)::int AS total FROM public."profiles" WHERE role::text <> $1`,
    [ACCOUNT_KEEP_ROLE]
  );
  return Number(rows[0].total);
};

const countKeptAccounts = async (client) => {
  const { rows } = await client.query(
    `SELECT COUNT(*)::int AS total FROM public."profiles" WHERE role::text = $1`,
    [ACCOUNT_KEEP_ROLE]
  );
  return Number(rows[0].total);
};

/**
 * Urutan hapus aman-FK: tabel yang TIDAK direferensikan tabel lain di dalam
 * himpunan DELETE dihapus lebih dulu, lalu induknya menyusul.
 *
 * Aturan: baris hanya boleh dihapus bila tidak ada tabel lain yang
 * mereferensikannya. Jadi `pendingChildren[T]` = jumlah tabel DELETE yang
 * mereferensikan T; T siap dihapus saat nilainya 0.
 */
const deletionOrder = (tables, edges) => {
  const nodes = new Set(tables);
  const parentsOf = new Map([...nodes].map((table) => [table, new Set()]));
  for (const edge of edges) {
    if (!nodes.has(edge.child) || !nodes.has(edge.parent)) continue;
    parentsOf.get(edge.child).add(edge.parent);
  }
  const pendingChildren = new Map([...nodes].map((table) => [table, 0]));
  for (const [, parents] of parentsOf) {
    for (const parent of parents) {
      pendingChildren.set(parent, pendingChildren.get(parent) + 1);
    }
  }
  const ready = [...nodes].filter((table) => pendingChildren.get(table) === 0);
  const order = [];
  while (ready.length > 0) {
    const table = ready.shift();
    order.push(table);
    for (const parent of parentsOf.get(table)) {
      const remaining = pendingChildren.get(parent) - 1;
      pendingChildren.set(parent, remaining);
      if (remaining === 0) ready.push(parent);
    }
  }
  if (order.length !== nodes.size) {
    const stuck = [...nodes].filter((table) => !order.includes(table));
    throw new Error(`Siklus dependensi terdeteksi pada tabel: ${stuck.join(', ')}`);
  }
  return order;
};


const main = async () => {
  const client = await pool.connect();
  try {
    const tablesResult = await client.query(
      `SELECT table_name FROM information_schema.tables
       WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
       ORDER BY table_name`
    );
    const allTables = tablesResult.rows
      .map((row) => row.table_name)
      .filter((table) => table !== '_prisma_migrations');

    const unknown = allTables.filter(
      (table) => !KEEP_TABLES.includes(table) && !DELETE_TABLES.includes(table)
    );
    const missingDelete = DELETE_TABLES.filter((table) => !allTables.includes(table));
    const missingKeep = KEEP_TABLES.filter((table) => !allTables.includes(table));

    const fkResult = await client.query(
      `SELECT child.relname AS child, parent.relname AS parent
       FROM pg_constraint c
       JOIN pg_class child ON child.oid = c.conrelid
       JOIN pg_class parent ON parent.oid = c.confrelid
       JOIN pg_namespace n ON n.oid = child.relnamespace
       WHERE c.contype = 'f' AND n.nspname = 'public'`
    );
    const edges = fkResult.rows;

    // Tabel KEEP tidak boleh bergantung pada tabel DELETE (akan melanggar FK).
    const keepDependsOnDelete = edges.filter(
      (edge) => KEEP_TABLES.includes(edge.child) && DELETE_TABLES.includes(edge.parent)
    );

    console.log('=== PEMBERSIHAN DATABASE ===');
    console.log(`Mode: ${APPLY ? 'APPLY (menghapus data)' : 'DRY-RUN (tidak mengubah data)'}`);
    console.log(`Tabel di database: ${allTables.length}`);
    if (unknown.length) {
      console.log(`\n[TOLAK] Tabel tidak terklasifikasi: ${unknown.join(', ')}`);
      console.log('  Tambahkan ke KEEP_TABLES atau DELETE_TABLES sebelum melanjutkan.');
      process.exitCode = 1;
      return;
    }
    if (missingDelete.length) {
      console.log(`[info] Tabel DELETE tidak ada di DB: ${missingDelete.join(', ')}`);
    }
    if (missingKeep.length) {
      console.log(`[info] Tabel KEEP tidak ada di DB: ${missingKeep.join(', ')}`);
    }
    if (keepDependsOnDelete.length) {
      console.log('\n[TOLAK] Tabel yang dipertahankan mereferensikan tabel yang akan dihapus:');
      for (const edge of keepDependsOnDelete) console.log(`  ${edge.child} -> ${edge.parent}`);
      process.exitCode = 1;
      return;
    }

    const presentDelete = DELETE_TABLES.filter((table) => allTables.includes(table));
    const presentKeep = KEEP_TABLES.filter((table) => allTables.includes(table));

    const beforeDelete = {};
    for (const table of presentDelete) beforeDelete[table] = await countRows(client, table);
    const beforeKeep = {};
    for (const table of presentKeep) beforeKeep[table] = await countRows(client, table);

    const totalDelete = Object.values(beforeDelete).reduce((sum, n) => sum + n, 0);
    const accountsToRemove = CLEAN_ACCOUNTS ? await countAccountsToRemove(client) : 0;
    const keptAccountsBefore = await countKeptAccounts(client);
    if (CLEAN_ACCOUNTS && keptAccountsBefore === 0) {
      console.log('\n[TOLAK] Tidak ada akun berperan admin; pembersihan akun dibatalkan');
      console.log('  agar akses Admin tidak hilang. Tidak ada perubahan.');
      process.exitCode = 1;
      return;
    }

    console.log('\n--- DIPERTAHANKAN ---');
    for (const table of presentKeep) {
      console.log(`  ${table.padEnd(28)} ${String(beforeKeep[table]).padStart(6)} baris`);
    }
    // Ringkasan akun per peran (hanya jumlah, bukan data pribadi).
    if (presentKeep.includes('profiles')) {
      const roles = await client.query(
        `SELECT role::text AS role, COUNT(*)::int AS total
         FROM public."profiles" GROUP BY role ORDER BY role`
      );
      const detail = roles.rows.map((row) => `${row.role}=${row.total}`).join(', ');
      console.log(`  akun per peran: ${detail || '(kosong)'}`);
      if (CLEAN_ACCOUNTS) {
        console.log(`  akun non-admin akan dihapus: ${accountsToRemove} (admin tetap ${keptAccountsBefore})`);
      } else {
        console.log('  (akun tidak dibersihkan; tambahkan --accounts bila diminta)');
      }
    }

    console.log('\n--- AKAN DIKOSONGKAN (urutan aman FK) ---');
    const order = deletionOrder(presentDelete, edges);
    for (const table of order) {
      console.log(`  ${table.padEnd(28)} ${String(beforeDelete[table]).padStart(6)} baris`);
    }
    console.log(`\nTotal baris data aplikasi yang dihapus: ${totalDelete}`);
    if (CLEAN_ACCOUNTS) console.log(`Total akun non-admin yang dihapus: ${accountsToRemove}`);

    if (!APPLY) {
      console.log('\nDRY-RUN selesai. Jalankan ulang dengan --apply untuk mengeksekusi.');
      return;
    }
    if (totalDelete === 0 && accountsToRemove === 0) {
      console.log('\nTidak ada data untuk dihapus. Tidak ada perubahan.');
      return;
    }

    await client.query('BEGIN');
    try {
      for (const table of order) {
        if (beforeDelete[table] === 0) continue;
        await client.query(`DELETE FROM public.${quote(table)}`);
      }
      // Akun non-admin dihapus setelah data aplikasi (tidak ada FK tersisa).
      // `organizer_profiles` ikut terhapus lewat ON DELETE CASCADE.
      if (CLEAN_ACCOUNTS && accountsToRemove > 0) {
        const removed = await client.query(
          `DELETE FROM public."profiles" WHERE role::text <> $1 RETURNING id`,
          [ACCOUNT_KEEP_ROLE]
        );
        if (removed.rowCount !== accountsToRemove) {
          throw new Error(
            `Jumlah akun terhapus tidak sesuai (${removed.rowCount} vs ${accountsToRemove}); rollback`
          );
        }
      }
      // Verifikasi data referensi tidak tersentuh.
      for (const table of presentKeep) {
        // Saat pembersihan akun aktif, `profiles` sengaja berubah dan
        // `organizer_profiles` ikut terhapus lewat ON DELETE CASCADE. Keduanya
        // diverifikasi terpisah di bawah.
        if (CLEAN_ACCOUNTS && (table === 'profiles' || table === 'organizer_profiles')) {
          continue;
        }
        const after = await countRows(client, table);
        if (after !== beforeKeep[table]) {
          throw new Error(`Tabel ${table} berubah (${beforeKeep[table]} -> ${after}); rollback`);
        }
      }
      // Pastikan akses Admin tetap ada setelah akun lain dihapus.
      if (CLEAN_ACCOUNTS) {
        const keptAfter = await countKeptAccounts(client);
        if (keptAfter !== keptAccountsBefore) {
          throw new Error(
            `Jumlah akun admin berubah (${keptAccountsBefore} -> ${keptAfter}); rollback`
          );
        }
        // Tidak boleh ada profil organizer tanpa akun (sisa cascade gagal).
        const orphans = await client.query(
          `SELECT COUNT(*)::int AS total FROM public."organizer_profiles" op
           LEFT JOIN public."profiles" p ON p.id = op.user_id
           WHERE p.id IS NULL`
        );
        if (Number(orphans.rows[0].total) !== 0) {
          throw new Error('Terdapat organizer_profiles tanpa akun induk; rollback');
        }
      }
      await client.query('COMMIT');
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    }

    console.log('\n--- HASIL SETELAH PEMBERSIHAN ---');
    for (const table of presentKeep) {
      const after = await countRows(client, table);
      const cascaded = CLEAN_ACCOUNTS && table === 'organizer_profiles';
      console.log(
        `  ${table.padEnd(28)} ${String(after).padStart(6)} baris`
        + (cascaded ? ' (ikut akun non-admin)' : ' (tetap)')
      );
    }
    let leftover = 0;
    for (const table of presentDelete) leftover += await countRows(client, table);
    console.log(`  Tabel aplikasi tersisa: ${leftover} baris`);
    if (CLEAN_ACCOUNTS && presentKeep.includes('profiles')) {
      const roles = await client.query(
        `SELECT role::text AS role, COUNT(*)::int AS total
         FROM public."profiles" GROUP BY role ORDER BY role`
      );
      const detail = roles.rows.map((row) => `${row.role}=${row.total}`).join(', ');
      console.log(`  akun tersisa: ${detail || '(kosong)'}`);
      const keptAfter = await countKeptAccounts(client);
      if (keptAfter !== keptAccountsBefore) {
        console.log(`  [PERINGATAN] jumlah admin berubah (${keptAccountsBefore} -> ${keptAfter})`);
      }
    }
    console.log('\nPembersihan selesai dalam satu transaksi.');
  } catch (error) {
    console.error(`\n[GAGAL] ${error.message}`);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
};

main();
