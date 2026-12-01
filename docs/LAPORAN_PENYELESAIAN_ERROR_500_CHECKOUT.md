# Laporan Penyelesaian Masalah — HTTP 500 saat "Ya, Lanjut ke Pembayaran"

## 1. Gejala yang Dilaporkan
Pada halaman **Konfirmasi Data** (`Konfirmasi Data` → tombol **"Ya, Lanjut ke Pembayaran"**) untuk event `626abac4-b729-4582-b79e-141d6b3da740` (tiket Reguler `Rp 10.000`, biaya admin 10% `Rp 1.000`, total `Rp 11.000`), aplikasi menampilkan galat:

> `AppException: Internal Server Error (status 500)`

---

## 2. Hasil Analisis Akar Masalah

Melalui inspeksi definisi fungsi PostgreSQL `public.create_event_order` di database aktif serta dry-run transaksi `POST /api/orders`, ditemukan penyebab pasti sebagai berikut:

1. Pada event `626abac4-b729-4582-b79e-141d6b3da740`, terdapat satu order lama berstatus `PENDING_PAYMENT` yang sudah melewati `expires_at` (`c46e16df-b08d-4a42-90b3-5958000f7eed`, `expires_at: 2026-11-30T10:30:59.667Z`).
2. Saat `POST /api/orders` dijalankan, stored function PostgreSQL `public.create_event_order` mencoba membersihkan order kedaluwarsa di dalam loop `FOR expired_order`:
   ```sql
   FOR reserved_item IN
     SELECT ticket_type_id, quantity
     FROM public.order_items
     WHERE order_id = expired_order.id
   ```
   serta:
   ```sql
   UPDATE public.order_payments
   SET status = 'EXPIRED', updated_at = pg_catalog.now()
   WHERE order_id = expired_order.id AND status = 'PENDING';
   ```
3. Pada bagian `DECLARE` fungsi `public.create_event_order`, terdapat variabel PL/pgSQL bernama **`quantity INTEGER;`** dan **`order_id UUID;`** yang bertabrakan langsung dengan nama kolom `order_items.quantity`, `order_items.order_id`, dan `order_payments.order_id` (tanpa alias tabel).
4. Ketika event belum punya order kedaluwarsa, loop itu tidak dieksekusi sehingga bug tersembunyi. Begitu ada order kedaluwarsa pertama, PostgreSQL langsung gagal dengan kode galat **`42702: column reference "quantity" is ambiguous`**.
5. Middleware [`errorMiddleware.js`](../backend/src/middleware/errorMiddleware.js) hanya memetakan kode SQL `22P02`, `23505`, `23503`, `23514`, `22001`, dan `P0001`, sehingga kode `42702` jatuh menjadi **HTTP 500 `Internal Server Error`**.

*(Catatan: Tambahan `syncTenPercentAdminFee` di `orderController.js` tidak menyebabkan error ini; galat `42702` terjadi di dalam `SELECT public.create_event_order(...)` sebelum `syncTenPercentAdminFee` dijalankan.)*

---

## 3. Perbaikan yang Diterapkan

### A. Perbaikan Langsung pada Backend (Tanpa Mengubah Schema/Migration DB)
* File: [`backend/src/controllers/orderController.js`](../backend/src/controllers/orderController.js)
* Di dalam transaksi atomik `createOrder` (`BEGIN ... COMMIT`), sebelum memanggil `public.create_event_order(...)`, backend kini memanggil fungsi DB resmi yang sudah tersedia:
  ```js
  await client.query(
    'SELECT public.expire_event_order_reservations($1)',
    [eventId]
  );
  ```
* `public.expire_event_order_reservations(p_event_id)` menjalankan logika pembersihan kedaluwarsa dan pelepasan `held` kuota yang identik **tanpa** mendeklarasikan variabel `quantity`/`order_id` yang bentrok.
* Akibatnya:
  1. Order kedaluwarsa dibersihkan lebih dulu secara atomik (kuota `held` yang tersangkut ikut dilepaskan).
  2. Ketika `public.create_event_order(...)` dipanggil setelahnya di transaksi yang sama, tidak ada lagi order kedaluwarsa yang memicu cabang buggy tersebut.
  3. Setelahnya, `syncTenPercentAdminFee(client, createdOrderId)` tetap menyelaraskan `service_fee = 10%` (`Rp 1.000` untuk tiket `Rp 10.000`) dan `grand_total = Rp 11.000` pada `event_orders` dan `order_payments`.

### B. Rancangan Perbaikan Permanen pada Database (Untuk Penanggung Jawab FINISHING)
* Laporan perubahan database di [`docs/LAPORAN_PERUBAHAN_DATABASE_BIAYA_ADMIN_10_PERSEN.md`](./LAPORAN_PERUBAHAN_DATABASE_BIAYA_ADMIN_10_PERSEN.md) sudah dilengkapi alias tabel (`public.order_items oi` → `oi.ticket_type_id, oi.quantity`, `oi.order_id`, dan `public.order_payments op` → `op.order_id`) di dalam SQL `CREATE OR REPLACE FUNCTION public.create_event_order(...)`, agar saat migration diterapkan oleh penanggung jawab **FINISHING**, kedua masalah (`biaya admin 10%` dan `42702 ambiguous column`) selesai permanen di level RPC PostgreSQL.

---

## 4. Hasil Verifikasi

| Pemeriksaan | Hasil | Detail |
|---|---|---|
| Dry-run transaksi DB (`BEGIN` → `expire_event_order_reservations` → `create_event_order` → `syncTenPercentAdminFee` → `ROLLBACK`) pada event `626abac4-b729-4582-b79e-141d6b3da740` (tiket `Reguler`) | **PASS** | `subtotal: '10000.00'`, `service_fee: '1000.00'`, `grand_total: '11000.00'`, `amount: '11000.00'` (0 baris DB termutasi karena `ROLLBACK`). |
| `npm run check` (`backend/`) | **PASS** | `Syntax OK: 68 JavaScript files checked.` |
| `npm run format:check` (`backend/`) | **PASS** | `Formatting check passed` |
| Backend live health (`http://127.0.0.1:5000/health`) | **PASS** | Server `nodemon` aktif (`"database":"connected"`). |
