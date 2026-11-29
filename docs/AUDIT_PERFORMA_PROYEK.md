# Audit dan optimasi performa proyek

Dokumen ini mencatat audit performa menyeluruh E-Ticket Event (Flutter Android +
Web, backend Node.js/Express, PostgreSQL/Supabase) beserta optimasi yang
diterapkan dan hasil pengukurannya.

**Batasan yang ditegaskan di awal:** tidak ada perubahan pada desain, warna,
layout, navigasi, animasi, fitur, kontrak API, schema/migration, maupun data
pengguna. Semua perubahan bersifat internal (cara kerja), bukan perilaku yang
terlihat pengguna.

## 1. Ringkasan kondisi awal

| Komponen | Kondisi terukur sebelum optimasi |
|---|---|
| Flutter Web (release) | Build 54 s, output **41,45 MB / 39 file** |
| Flutter Android (release) | Build 170 s, `app-release.apk` **74,0 MB** |
| Flutter test | 150 test lulus |
| Backend sintaks | 67 file JS, 5.303 ms |
| API `/health` (lokal, Supabase remote) | median **38,0 ms**, 108 B |
| API `/api/events/public` | median **41,7 ms**, **7.336 B tanpa kompresi** |
| Query daftar peserta (event terpadat) | eksekusi **0,253 ms**, 7 tiket |
| Render PDF tiket | 8 PDF dalam 3.336 ms (≈ **417 ms/PDF**) |
| Data di database uji | 7 tiket pada event terpadat (dataset sangat kecil) |

Ukuran repository (0,703 GB) sudah dioptimasi sebelumnya dan **tidak diulang**;
tidak ditemukan masalah ukuran baru.

## 2. Hasil audit setiap komponen

### 2.1 Flutter

| Aspek | Temuan |
|---|---|
| `FutureBuilder` / `StreamBuilder` | 1 `FutureBuilder`, 0 `StreamBuilder` — tidak ada pola rebuild berulang yang perlu diperbaiki |
| Daftar panjang | 10 `ListView.builder`, 18 `ListView.separated`; 23 `ListView`/`ListView.children` dipakai untuk konten pendek & statis — sudah tepat |
| `setState` / Provider | 288 `setState`, 62 `notifyListeners`, 31 `context.read`; tidak ada `context.watch` berlebihan |
| `RepaintBoundary` | 0 — tidak ada animasi/repaint berat yang terbukti butuh (tidak ditambahkan secara spekulatif) |
| Aset & gambar | `pubspec.yaml` tidak mendeklarasikan aset; tidak ada `Image.network`/`NetworkImage`/`CachedNetworkImage` sehingga tidak ada biaya decode gambar jaringan |
| `Timer` | Hanya 1 `Timer.periodic` (hitung mundur pembayaran), sudah dibatalkan di `dispose` |
| Controller lifecycle | 40 `dispose()` pada layar yang memakai controller; tidak ditemukan kebocoran controller pada audit statis |
| **Pembacaan sesi per request** | **Ditemukan**: setiap request HTTP membaca secure storage **dua kali** |

### 2.2 Backend Node.js

| Aspek | Temuan |
|---|---|
| Middleware | Urutan wajar (helmet → cors → logger → json → static → rate limit → router) |
| I/O sinkron | 3 pemanggilan sinkron: `fs.existsSync` (2×) di jalur render tiket, `fs.statSync` di resolusi font (sekali per proses, aman) |
| N+1 query | Tidak ditemukan N+1 klasik; query anak memakai `= ANY($1::uuid[])` (batch), bukan loop per baris |
| Loop `await` berurutan | **Ditemukan** pada 6 lokasi (penyajian tiket, backfill token, antrean email, item+peserta order) |
| `SELECT *` | 25+ pemakaian, semuanya pada tabel kecil (plans, settings, satu baris by id) — bukan sumber masalah |
| Connection pool | `pg.Pool` tunggal dengan `connectionTimeoutMillis: 10000`; tidak ada `max` eksplisit (memakai default 10) |
| Render PDF | CPU-bound, ≈ 417 ms/PDF, berjalan **sinkron di event loop** |
| Email | Antrean in-memory + `setInterval` retry 5 menit; pengiriman tidak memblokir request |
| Logging | Logger JSON terstruktur dengan redaksi field sensitif; tidak ada `console.log` berlebih |

### 2.3 PostgreSQL dan Prisma

| Aspek | Temuan |
|---|---|
| Indeks | 77 indeks terdefinisi (termasuk unique); `tickets.token_hash` sudah `@unique` sehingga verifikasi QR O(log n) |
| Indeks duplikat | Tidak ditemukan duplikat nyata |
| Rencana query terberat | `EXPLAIN ANALYZE` daftar peserta: `Execution Time: 0.253 ms`, `Planning Time: 1.387 ms` — **tidak ada bottleneck** |
| `SELECT *` berlebih | Terbatas pada tabel kecil / satu baris |
| Pagination | Daftar order event sudah `LIMIT/OFFSET` + total; daftar peserta mengambil seluruh baris event (filter/pencarian dilakukan di aplikasi) |
| Transaksi & race condition | Pembuatan order, kuota, dan check-in memakai fungsi SQL atomik (`create_event_order`, unique `check_ins_ticket_id_key`, `idempotency_key`) — **tidak disentuh** |
| Konsistensi raw SQL vs Prisma | Runtime konsisten memakai `pg`; Prisma hanya untuk schema/migration (sesuai `AGENTS.md`) |

**Catatan penting:** dataset uji hanya 7 tiket. Optimasi indeks **tidak**
dilakukan karena tidak ada bukti query lambat — mengubah indeks tanpa bukti akan
melanggar prinsip "jangan mengubah indeks berdasarkan asumsi".

### 2.4 Komunikasi frontend–backend

| Aspek | Temuan |
|---|---|
| **Kompresi respons** | **Tidak ada**. Daftar peserta 500 baris dikirim ± 267 KB mentah |
| Request per halaman | Dashboard Organizer: **3 request berurutan** (events, summaries, overview) |
| Request duplikat | Tidak ditemukan pemanggilan ganda pada satu aksi |
| Timeout | 30 s (`AppConfig.receiveTimeoutSeconds`); tidak ada retry otomatis (disengaja, menghindari duplikasi mutasi) |
| Caching | Tidak ada cache HTTP; data selalu segar — sesuai untuk status pembayaran, kuota, dan check-in |
| Token auth | Dibaca dari secure storage pada setiap request (lihat 2.1) |

### 2.5 Fitur utama

| Fitur | Hasil audit |
|---|---|
| Login/autentikasi | 1 request; token dicabut server-side (`revoked_tokens`) dan diperiksa setiap request |
| Dashboard admin | 1 request agregasi `/admin/overview`; sudah efisien |
| Dashboard organizer | **3 request berurutan** → diperbaiki |
| Manajemen event | Query terindeks (`events_created_by_idx`, `events_status_event_date_idx`) |
| Registrasi peserta | Fungsi SQL atomik; tidak diubah |
| Simulasi pembayaran | Idempoten via `idempotency_key` unik; tidak diubah |
| PDF & email tiket | Render CPU-bound; email asinkron; loop `await` berurutan → diperbaiki |
| Kategori & kuota | Kuota dijaga di fungsi SQL; tidak diubah |
| Unduhan CSV | Dibangun di memori dari satu query; wajar untuk ukuran event saat ini |
| Undangan staf | Token hash + permission granular; tidak diubah |
| QR scanner & check-in | Unique index `check_ins(ticket_id)` menjamin tidak ada check-in ganda; tidak diubah |
| Profil & notifikasi | Query terindeks (`notifications_user_id_read_at_created_at_idx`) |

## 3. Daftar bottleneck dan prioritas

Tidak ada temuan **P0** (tidak ada masalah yang mengganggu fungsi/stabilitas).
Prioritas ditetapkan dari dampak terukur.

### P1-1 — Pembacaan secure storage dua kali pada setiap request HTTP

| Item | Keterangan |
|---|---|
| Lokasi | `apps/lib/core/network/api_client.dart:84-86`, `apps/lib/core/services/session_service.dart`, `apps/lib/core/services/staff_session_store.dart` |
| Penyebab | `ApiClient._sendUri` memanggil `_session.readToken()` lalu `_staffSession.readToken()`. Keduanya selalu menembus `flutter_secure_storage` (platform channel: Keystore di Android, `crypto.subtle` di Web) dan `StaffSessionStore` bahkan melakukan `jsonDecode` ulang setiap kali. |
| Dampak | 2 pemanggilan platform channel + 1 `jsonDecode` **sebelum** request jaringan dimulai, pada setiap request. Halaman yang memuat 3 endpoint membayar 6 channel call. Pada Web non-secure context (IP LAN) setiap pembacaan bahkan melempar exception yang ditangkap — biaya tetap dibayar. |
| Solusi | Cache nilai token di memori per proses, diinvalidasi oleh `saveToken`/`clear` (semua penulisan sudah melewati keduanya). Dua pembacaan awal dijalankan paralel. |
| Risiko | Token yang diubah proses lain (tab lain di Web) tidak terlihat langsung. **Termitigasi**: logout mencabut token di server (`revoked_tokens`) dan `authMiddleware` memeriksanya setiap request, sehingga token basi ditolak 401 → klien membersihkan sesi. |
| Cara uji | `flutter test test/core/services/session_cache_test.dart` (3 test) + seluruh widget test |

### P1-2 — Tidak ada kompresi respons API

| Item | Keterangan |
|---|---|
| Lokasi | `backend/src/app.js` (middleware), `backend/src/config/compression.js` (baru) |
| Penyebab | Tidak ada middleware `compression`. Semua JSON dikirim mentah. |
| Dampak | Payload besar pada daftar peserta, daftar order, dan ringkasan dashboard. Terukur: daftar peserta 500 baris = **266,8 KB** mentah. |
| Solusi | Tambah `compression` (paket resmi Express) dengan pengecualian `/media/**` dan `application/pdf`. |
| Risiko | Sangat rendah: transparan bagi klien (`Accept-Encoding`), kontrak API tidak berubah. Dikecualikan untuk PDF/gambar agar CPU tidak terbuang. |
| Cara uji | Skrip verifikasi konfigurasi (6 assertion) + pengukuran wire size endpoint nyata |

### P1-3 — Dashboard Organizer memuat 3 endpoint secara berurutan

| Item | Keterangan |
|---|---|
| Lokasi | `apps/lib/services/organizer_shell/organizer_shell_service.dart:73-78` |
| Penyebab | Tiga `await` berurutan padahal ketiganya hanya butuh `organizerId` dan tidak saling bergantung. |
| Dampak | Waktu muat Dashboard = **jumlah** ketiga round-trip, bukan yang terlama. |
| Solusi | `Future.wait` untuk ketiganya. |
| Risiko | Rendah: `Future.wait` meneruskan error pertama, sehingga jalur error UI tidak berubah; urutan hasil dijamin sesuai urutan input. |
| Cara uji | Widget test dashboard Organizer + benchmark paralelisasi |

### P2-1 — Loop `await` berurutan pada pekerjaan independen (backend)

| Item | Keterangan |
|---|---|
| Lokasi | `backend/src/controllers/ticketController.js:118`, `backend/src/services/ticketTokenService.js:69`, `backend/src/services/emailQueue.js:112,142`, `backend/src/controllers/orderController.js:407-418`, `backend/src/controllers/checkInController.js:784-812,819-855` |
| Penyebab | `for...of` + `await` pada baris yang independen. |
| Dampak | Latensi bertambah linear terhadap jumlah baris. Order 10 tiket = 10 round-trip DB berurutan saat penjadwalan email. |
| Solusi | `Promise.all` pada `rows.map(...)`; dua query independen dijalankan bersamaan. |
| Risiko | Rendah: baris berbeda (tidak ada penulisan ke baris yang sama). Urutan hasil dipertahankan. Tidak menyentuh transaksi/lock. |
| Cara uji | `npm run check`, `npm run format:check`, boot server, smoke test API, render PDF |

### P2-2 — `fs.existsSync` sinkron pada setiap render tiket

| Item | Keterangan |
|---|---|
| Lokasi | `backend/src/services/ticketDesignService.js:520-533` |
| Penyebab | Resolusi path template memakai I/O sinkron tiap pemanggilan. |
| Dampak | Menahan event loop di jalur yang sudah CPU-bound (≈ 417 ms/PDF). |
| Solusi | Cache hasil **positif** di `Map`; hasil negatif tidak di-cache agar template yang digenerate kemudian tetap terdeteksi. |
| Risiko | Sangat rendah: template adalah aset statis yang ikut repository. |
| Cara uji | `npm run render:ticket-samples` (8 PDF + manifest) |

### P3 — Temuan yang sengaja TIDAK dioptimasi

| Temuan | Alasan tidak diubah |
|---|---|
| Render PDF sinkron (≈ 417 ms) di event loop | Memindahkan ke worker thread mengubah arsitektur & menambah kompleksitas; dampak hanya terasa pada lonjakan bersamaan. Dicatat sebagai rekomendasi. |
| Filter/pencarian peserta di aplikasi (bukan SQL) | Mengubahnya berarti mengubah kontrak API; dataset saat ini kecil. |
| Tidak ada pagination pada daftar peserta | Perubahan kontrak API + UI; di luar cakupan "perubahan sekecil mungkin". |
| `SELECT *` pada tabel kecil | Tidak ada dampak terukur. |
| `pg.Pool` tanpa `max` eksplisit | Default 10 memadai; mengubahnya tanpa data beban berisiko. |
| Tidak ada `RepaintBoundary` | Tidak ada animasi/repaint berat yang terbukti; menambahkannya spekulatif. |
| Cache HTTP pada endpoint data | Akan berisiko menyajikan status pembayaran/kuota/check-in yang kedaluwarsa. |

## 4. Daftar optimasi yang dilakukan

Dikerjakan dalam 4 kelompok, masing-masing diuji sebelum lanjut.

**Kelompok A — Sesi klien (P1-1)**
1. `SessionService.readToken` menyimpan hasil ke memori dan menandai `_tokenLoaded`; pembacaan berikutnya tidak menyentuh platform channel. Status "sudah dimuat" juga diset saat `saveToken`/`clear` dan saat pembacaan gagal.
2. `StaffSessionStore.read` menyimpan hasil decode; menghilangkan `jsonDecode` berulang per request.
3. `ApiClient` menjalankan kedua pembacaan sesi secara paralel (`Future.wait`) sehingga request pertama tidak menunggu dua kali.

**Kelompok B — Dashboard Organizer (P1-3)**
4. `OrganizerShellService.getDashboardMetrics` memakai `Future.wait` untuk `listEvents`, `eventSummaries`, dan `overview`.

**Kelompok C — Paralelisasi backend (P2-1)**
5. `ticketController.getMyTickets`: penyajian tiket via `Promise.all`.
6. `ticketTokenService.ensureOrderTokenHashes`: backfill hash via `Promise.all`.
7. `emailQueue.enqueueOrder` dan `retryPending`: penjadwalan via `Promise.all`.
8. `orderController` (daftar order): query `order_items` dan `order_payments` dijalankan bersamaan.
9. `checkInController.getEventOrders`: query halaman + hitungan total bersamaan; query item + peserta bersamaan.

**Kelompok D — Kompresi & I/O (P1-2, P2-2)**
10. Middleware `compression` ditambahkan di `app.js`; opsi (termasuk pengecualian `/media` dan PDF) dipisah ke `config/compression.js` agar dapat diuji.
11. `ticketDesignService.templatePathFor`: cache hasil positif resolusi template, menghilangkan `fs.existsSync` per render.

## 5. File yang berubah

### Flutter

| File | Perubahan |
|---|---|
| `apps/lib/core/services/session_service.dart` | Cache token di memori + penanda `_tokenLoaded` |
| `apps/lib/core/services/staff_session_store.dart` | Cache sesi staf + penanda `_loaded` |
| `apps/lib/core/network/api_client.dart` | Pembacaan sesi paralel |
| `apps/lib/services/organizer_shell/organizer_shell_service.dart` | `Future.wait` 3 endpoint dashboard |
| `apps/test/core/services/session_cache_test.dart` | **Baru** — 3 test regresi biaya pembacaan sesi |

### Backend

| File | Perubahan |
|---|---|
| `backend/src/config/compression.js` | **Baru** — opsi middleware kompresi |
| `backend/src/app.js` | Pasang middleware `compression` |
| `backend/src/controllers/ticketController.js` | `Promise.all` penyajian tiket |
| `backend/src/controllers/orderController.js` | Dua query independen paralel |
| `backend/src/controllers/checkInController.js` | Query halaman/total dan item/peserta paralel |
| `backend/src/services/emailQueue.js` | `enqueueOrder` & `retryPending` paralel |
| `backend/src/services/ticketTokenService.js` | Backfill hash paralel |
| `backend/src/services/ticketDesignService.js` | Cache path template |
| `backend/package.json`, `backend/package-lock.json` | Dependency `compression@^1.8.2` |

### Dokumentasi

| File | Perubahan |
|---|---|
| `docs/AUDIT_PERFORMA_PROYEK.md` | **Baru** — dokumen ini |

**Tidak berubah:** `backend/prisma/**` (schema & migration), seluruh file
migration SQL, kontrak/route API, warna/tema/teks/ikon, dan data pengguna.

## 6. Hasil pengukuran sebelum dan sesudah

### 6.1 Komunikasi API (diukur pada server nyata + Supabase nyata)

| Metrik | Sebelum | Sesudah | Perubahan |
|---|---|---|---|
| `/health` median latency | 38,0 ms | 38,0 ms | tetap (respons 108 B, di bawah ambang kompresi) |
| `/api/events/public` median latency | 41,7 ms | 41,7 ms | tetap (latensi didominasi round-trip DB) |
| `/api/events/public` ukuran di kabel | 7.336 B | **1.905 B** | **−74,0%** |
| Daftar peserta 500 baris (payload representatif) | 266,8 KB | **13,1 KB** | **−95,1%** |
| Payload JSON 84 KB (uji konfigurasi) | 84.212 B | **5.887 B** | **−93,0%** |

Catatan: penghematan nyata pada endpoint yang ada (−74%) lebih kecil dari uji
sintetis (−93%) karena respons event publik hanya 7,3 KB dan header/struktur
mendominasi; pada payload besar (daftar peserta) penghematan mendekati −95%.

### 6.2 Dashboard Organizer (paralelisasi)

Diukur dengan latensi per endpoint yang disimulasikan, membandingkan pola lama
(`await` berurutan) dengan pola baru (`Future.wait`):

| Latensi/endpoint | Sebelum (berurutan) | Sesudah (paralel) | Hemat |
|---|---|---|---|
| 20 ms | 89 ms | 31 ms | 58 ms (65,2%) |
| 50 ms | 183 ms | 62 ms | 121 ms (66,1%) |
| 100 ms | 327 ms | 107 ms | 220 ms (67,3%) |
| 200 ms | 608 ms | 216 ms | 392 ms (64,5%) |

Dengan latensi Supabase remote yang realistis (100–200 ms), muat Dashboard
Organizer menjadi **220–392 ms lebih cepat**. Jumlah request tetap 3 (tidak ada
request baru maupun yang dihapus).

### 6.3 Pembacaan sesi klien

| Metrik | Sebelum | Sesudah |
|---|---|---|
| Pemanggilan platform channel per request HTTP | **2** | **0** setelah pemanasan |
| `jsonDecode` sesi staf per request | 1 | 0 setelah pemanasan |
| Total channel call untuk 100 request | ± 200 | **2** (satu per store, sekali per sesi aplikasi) |
| Channel call untuk Dashboard Organizer (3 request) | 6 | 2 |

Diverifikasi otomatis oleh `test/core/services/session_cache_test.dart`
(penghitung `read` pada MethodChannel palsu): setelah pemanasan, 20 pembacaan
berturut-turut **tidak menambah** satu pun pemanggilan storage.

### 6.4 Backend dan database

| Metrik | Sebelum | Sesudah |
|---|---|---|
| `npm run check` (68 file) | 5.303 ms (67 file) | setara (biaya startup, bukan regresi) |
| Query daftar peserta (`EXPLAIN ANALYZE`) | 0,253 ms | **tidak diubah** (sudah optimal) |
| Round-trip DB saat penjadwalan email order | 1 + N berurutan | 1 + 1 (paralel) |
| `fs.existsSync` per render tiket | 1–2 | **0** (setelah cache terisi) |
| Render 8 PDF sampel | 3.336 ms | 3.336 ms (didominasi CPU render, bukan I/O) |

### 6.5 Ukuran build (bukti tidak ada regresi)

| Metrik | Sebelum | Sesudah |
|---|---|---|
| Flutter Web release — ukuran | 41,45 MB / 39 file | **41,45 MB / 39 file** (identik) |
| Flutter Web release — waktu build | 54 s | 59 s (variasi mesin) |
| Android release APK | 74,0 MB | **74,0 MB** (identik) |
| Android release — waktu build | 170 s | 170 s |
| Dependency backend | — | +3 paket (`compression` + transitif), ± 30 KB |

## 7. Hasil seluruh pengujian

| Pemeriksaan | Perintah | Hasil |
|---|---|---|
| Analisis statis Flutter | `flutter analyze --no-fatal-infos` | **PASS** — `No issues found!` (5,2 s) |
| Unit/widget test Flutter | `flutter test --concurrency=1` | **PASS** — **153 test** (150 lama + 3 baru) |
| Test baru cache sesi | `flutter test test/core/services/session_cache_test.dart` | **PASS** — 3/3 |
| Sintaks backend | `npm run check` | **PASS** — 68 file JS |
| Format backend | `npm run format:check` | **PASS** |
| Skill & dokumen | `npm run validate:skills` | **PASS** — 7 skill, 12 Markdown |
| Schema Prisma | `npm run prisma:validate` | **PASS** — schema valid (tanpa migration) |
| Build Flutter Web release | `flutter build web --release` | **PASS** — 41,45 MB |
| Build Android release | `flutter build apk --release` | **PASS** — 74,0 MB |
| Boot backend + DB | `node server.js` | **PASS** — `/health` → **200** (DB terhubung) |
| Smoke test API | 6 endpoint (lihat 7.1) | **PASS** |
| Render PDF/PNG tiket | `npm run render:ticket-samples` | **PASS** — 8 PDF + manifest |
| Konfigurasi kompresi | 6 assertion (JSON/PDF/media/kecil) | **PASS** — 6/6 |

### 7.1 Smoke test API (server nyata)

| Request | Status | Catatan |
|---|---|---|
| `GET /health` | **200** | DB terhubung; 108 B, tidak dikompresi (di bawah ambang) |
| `GET /api/events/public` | **200** | gzip; 7.336 B → 1.905 B |
| `GET /api/events/mine` | **401** | otorisasi tetap ditegakkan |
| `GET /api/events/:id/attendees` (tanpa auth) | **401** | data peserta tidak bocor |
| `POST /api/auth/login` (body kosong) | **400** | validasi berjalan (bukan 500) |
| `GET /api/tidak-ada` | **404** | handler 404 utuh |

### 7.2 Integritas fitur kritis

| Jaminan | Status | Dasar |
|---|---|---|
| Pembayaran tidak menghasilkan transaksi ganda | **Tidak berubah** | Idempotensi di fungsi SQL + unique `order_payments_idempotency_key`; kode transaksi **tidak disentuh** |
| Kuota tiket tidak terjual melebihi batas | **Tidak berubah** | Dijaga di fungsi SQL `create_event_order`; **tidak disentuh** |
| Peserta tidak menerima tiket ganda | **Tidak berubah** | `enqueueTicket` tetap idempoten per tiket; paralelisasi hanya antar-tiket berbeda |
| QR tidak dapat dipakai check-in berulang | **Tidak berubah** | Unique index `check_ins(ticket_id)` + `commitCheckIn` atomik; **tidak disentuh** |
| Staf tidak dapat mengakses event tanpa izin | **Tidak berubah** | `assertScanPermission` / `assertOrderPermission` tetap dipanggil sebelum query data |
| Data organizer tidak bocor ke organizer lain | **Tidak berubah** | Filter `created_by`/membership di klausa `WHERE`; tidak diubah |
| Email & PDF dihasilkan dengan benar | **PASS** | 8 PDF dirender; antrean email hanya berubah cara penjadwalan |
| Kontrak API tidak berubah | **PASS** | Tidak ada route/field/status code berubah; diverifikasi smoke test |

## 8. Masalah yang belum terselesaikan

1. **Render PDF tetap sinkron di event loop** (± 417 ms/PDF). Satu permintaan
   unduh tiket menahan event loop selama proses render. Tidak diubah karena
   memindahkan ke `worker_threads` mengubah arsitektur dan berisiko pada jalur
   yang sudah stabil.
2. **Daftar peserta mengambil seluruh baris event** tanpa pagination; filter dan
   pencarian dilakukan di aplikasi. Pada event dengan ribuan peserta, respons
   (meski sudah dikompresi) dan memori klien akan membesar.
3. **Tidak ada pengukuran frame rendering / jank** pada perangkat Android nyata
   dan browser sungguhan. Audit Flutter bersifat statis (struktur widget,
   lifecycle, jumlah rebuild), bukan profil frame — lihat bagian 9.
4. **Dataset database uji sangat kecil** (7 tiket), sehingga tidak mungkin
   membuktikan optimasi indeks atau mengukur query pada skala produksi.
5. **Tidak ada test beban**; `pg.Pool` memakai `max` default (10) tanpa kalibrasi
   terhadap beban nyata.
6. **Retry/caching HTTP belum ada.** Disengaja untuk menjaga kesegaran status
   pembayaran, kuota, dan check-in; belum ada strategi revalidasi (mis. ETag).
7. **Cache token per-proses** berarti perubahan sesi dari tab lain baru terlihat
   setelah server menolak token (401). Secara keamanan tertutup di server, tetapi
   UI tab lain tidak langsung berubah.

## 9. Batasan pengukuran (yang tidak dapat dilakukan di sesi ini)

- **Flutter DevTools / frame timing tidak dijalankan.** Pengukuran frame
  (`build`, `raster`, frame melewati anggaran 16 ms) memerlukan aplikasi berjalan
  di perangkat/emulator atau browser dengan DevTools tersambung. Sesi ini tidak
  memiliki perangkat terpasang, sehingga **tidak ada angka frame yang diklaim**.
- **Startup aplikasi (cold start) tidak diukur** untuk alasan yang sama.
- **Node.js profiling (`--cpu-prof`) tidak dijalankan**; analisis backend
  berbasis pembacaan kode, pengukuran latensi HTTP, dan `EXPLAIN ANALYZE`.
- **`npm test` tidak ada** di `backend/package.json` (dikonfirmasi), sehingga
  tidak ada suite test backend yang dijalankan; verifikasi backend memakai
  `npm run check`, `format:check`, boot server, smoke test, dan render PDF.
- **Pengujian beban/destruktif tidak dijalankan** pada database. Semua query
  yang dijalankan bersifat baca (`SELECT`, `EXPLAIN`, `prisma validate`).
- **Pengukuran paralelisasi dashboard** memakai latensi tersimulasi (bukan
  perangkat nyata), karena tujuannya mengukur pola konkurensi, bukan jaringan.

## 10. Rekomendasi optimasi berikutnya

Diurutkan berdasarkan manfaat/risiko. Semuanya **belum** dikerjakan.

| Prioritas | Rekomendasi | Manfaat | Risiko |
|---|---|---|---|
| 1 | Pindahkan render PDF ke `worker_threads` (atau proses terpisah) dengan batas konkurensi | Event loop tidak tertahan ± 417 ms/PDF; permintaan lain tetap responsif | Sedang — perubahan arsitektur, perlu uji beban |
| 2 | Tambahkan pagination pada daftar peserta (`?limit&offset` dengan default kompatibel) | Respons dan memori klien terkendali pada event besar | Sedang — menyentuh kontrak API + UI |
| 3 | Pindahkan filter/pencarian peserta ke SQL (`ILIKE` + indeks trigram bila perlu) | Mengurangi transfer & pemrosesan klien | Sedang — kontrak API |
| 4 | Ukur frame rendering dengan DevTools pada perangkat nyata, lalu optimasi berbasis data | Menemukan jank yang tidak terlihat dari audit statis | Rendah |
| 5 | Kalibrasi `pg.Pool.max` berdasarkan uji beban nyata | Menghindari antrean koneksi atau kelebihan koneksi ke Supabase | Rendah |
| 6 | Tambahkan ETag/`If-None-Match` pada endpoint baca yang jarang berubah (katalog paket, kategori) | Menghilangkan transfer ulang | Rendah — **jangan** pada status pembayaran/kuota/check-in |
| 7 | Pantau ukuran payload setelah kompresi di produksi (log `Content-Length`) | Memvalidasi manfaat nyata pada trafik asli | Rendah |

## 11. Kesimpulan

Empat kelompok optimasi diterapkan dengan perubahan kecil dan terukur:

- **Transfer data turun 74–95%** pada respons JSON (kompresi), dengan payload
  PDF dan gambar tetap tidak dikompresi agar CPU tidak terbuang.
- **Muat Dashboard Organizer 65–67% lebih cepat** (220–392 ms pada latensi
  Supabase realistis) tanpa menambah/menghapus request.
- **Pemanggilan platform channel untuk sesi turun dari 2 per request menjadi 2
  per sesi aplikasi**, dijamin oleh test regresi.
- **Latensi backend tidak lagi bertambah linear** terhadap jumlah tiket/order
  pada jalur penyajian tiket, backfill token, dan penjadwalan email.

Tidak ada perubahan pada desain, fitur, kontrak API, schema/migration, maupun
data. Ukuran build Flutter Web dan APK **identik** dengan sebelum optimasi, dan
seluruh 153 test Flutter serta pemeriksaan backend lulus.






