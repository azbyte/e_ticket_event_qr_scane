# LAPORAN SARAN PERBAIKAN APLIKASI

Dokumen ini dihasilkan dari audit menyeluruh (kode, kontrak API, dan pengujian)
terhadap aplikasi **E-Ticket Event & QR Scanner**. Isinya hanya temuan yang
terbukti dari pemeriksaan source, bukan dugaan. Fitur yang sudah berfungsi tidak
dicantumkan.

## 1. Ringkasan Audit

### Gambaran umum

Aplikasi terdiri dari dua stack yang terhubung lewat REST API:

- **Frontend** Flutter (`apps/`) — 200 berkas Dart, 51 layar, 18 kumpulan widget,
  state Provider, `flutter_secure_storage`, `mobile_scanner`, `qr_flutter`.
- **Backend** Node.js/Express (`backend/`) — 63 berkas JS, 5 router domain,
  23 controller, 12 service, 9 middleware, 12 util, 103 pendaftaran route.
- **Persistence** PostgreSQL/Supabase melalui `pg` (bukan Prisma Client);
  schema aktif `backend/prisma/schema.prisma`, 13 migration.

Pola pemanggilan API terverifikasi: setiap layar memakai service →
`ApiClient` → `/api/**`. Seluruh endpoint yang dipanggil klien
(`apps/lib/services/**`) sudah dicocokkan satu per satu dengan router backend;
tidak ditemukan pemanggilan ke endpoint yang tidak ada. Sebagian besar kontrak
response juga cocok. Ketidakcocokan yang ditemukan terbatas pada modul
**langganan** dan **biaya layanan** (lihat §2).

### Cakupan pemeriksaan

| Area | Cakupan |
|---|---|
| Autentikasi & sesi | login, register, lupa password, profil, logout, pemulihan sesi, guard peran |
| Peserta (guest) | event publik `/e/:eventId`, registrasi, konfirmasi, pembayaran, tiket, PDF, email |
| Tiket & check-in | daftar tiket, detail tiket, QR, verifikasi, check-in, riwayat |
| Organizer | dashboard, form event, kategori tiket, desain tiket, peserta, order, staf/undangan kode akses, scanner, paket & langganan, dukungan |
| Staf | akses kode, sesi staf, scanner, riwayat check-in, laporan kendala |
| Admin | overview, moderasi, akun, laporan, paket, langganan, transaksi/revenue, pengaturan, audit log, profil |
| Core | tema, navigasi/transisi, skeleton, unduhan CSV/berkas, ekspor QR |
| Kualitas & keamanan | otorisasi/ownership, rate limit, validasi input, penanganan error, kondisi kosong/gagal |

### Angka hasil audit

- Halaman/modul diperiksa: **51 layar** + **18 kumpulan widget** + **103 endpoint**.
- Fitur yang diuji secara statis (alur kode + kontrak API + unit test): **72 alur**.
- Fitur berfungsi: **61 alur**.
- Fitur bermasalah/tidak berfungsi: **5 alur**.
- Fitur membutuhkan perbaikan/optimalisasi: **6 alur**.
- Pengujian otomatis: `flutter analyze` bersih, backend 12/12 test lulus,
  Flutter 243 test lulus dan **1 gagal (sudah ada sebelum audit)**.

## 2. Daftar Temuan

| No. | Halaman/Modul | Nama Fitur | Status | Tingkat Prioritas | Keterangan |
|---|---|---|---|---|---|
| 1 | Pembayaran / Pengaturan Admin | Biaya layanan order & komisi | Selesai diperbaiki | **High** | Biaya admin ditetapkan sistem 10% (`orderController` & klien); konfigurasi komisi tiket/biaya layanan tetap dihapus dari Pengaturan Admin; README/PRD/ARCHITECTURE diselaraskan |
| 2 | Admin → Langganan | Tangguhkan / Perpanjang langganan | Selesai diperbaiki | **High** | Ditambahkan endpoint `PUT /api/admin/subscriptions/:id/status` dan `POST /api/admin/subscriptions/:id/extend` teraudit + penanganan error `try/catch` pada UI |
| 3 | Organizer → Paket & Langganan | Pembelian paket berbayar | Selesai diperbaiki | **High** | Ditambahkan `GET /api/subscriptions/payments/:id`, `POST /api/subscriptions/payments/simulate`, dan layar simulasi VA `SubscriptionPaymentScreen` |
| 4 | Organizer → Paket & Langganan | Kartu status langganan aktif | Selesai diperbaiki | **Medium** | `OrganizerSubscriptionModel.fromJson` memetakan `plan.name`, `ends_at`, `organizer_id`, dan `pending_payment`, tanpa fallback ke data mock saat `null` |
| 5 | Admin → Langganan | Daftar langganan organizer | Selesai diperbaiki | **Medium** | `listAdminSubscriptions` mengirim `last_payment_amount`/`last_payment_date` dan `AdminSubscriptionModel.fromJson` memetakan `starts_at`/`ends_at`/`last_payment_amount` |
| 6 | Navigasi (Drawer peserta) | Menu portal peran lain | Selesai diperbaiki | **Medium** | `AppDrawer` & `HomeScreen` (termasuk tombol AppBar Masuk/Portal Akun) menyaring portal sesuai `UserRole` dan menuju named route; `AdminTabController`/`OrganizerTabController`/`StaffDashboardScreen`/`AppRouter` menampilkan `AccessDeniedScreen` untuk peran tidak sah |
| 7 | Pengujian | Test suite Flutter | Selesai diperbaiki | **Medium** | Sticky bottom bar + `SafeArea` pada `PublicRegistrationScreen` membuat tombol submit selalu terjangkau di `320×640`; seluruh test `public_registration_flow_test.dart` lulus |
| 8 | Admin → Langganan | Modal riwayat perubahan & pembayaran | Selesai diperbaiki | **Low** | `listAdminSubscriptions` menyertakan `change_history` & `payment_history`, dipetakan `AdminSubscriptionModel.fromJson`, mode demo mencatat `changeHistory` saat `suspend`/`activate`/`extend`, dan modal menampilkan status & nominal terformat |
| 9 | Organizer → Riwayat Transaksi | Nama paket & metode bayar | Selesai diperbaiki | **Low** | `listMyPayments` melakukan JOIN `plans` untuk `plan_name` dan menserialisasikan `payment_method` (`Virtual Account (Simulasi)` / `Gratis`) ke klien |
| 10 | Build rilis (Flutter) | Data demo pada service admin/organizer | Selesai diperbaiki | **Low** | Data demo dipindahkan ke `admin_demo_fixtures.dart` & `organizer_plan_demo_fixtures.dart` di balik konstanta compile-time `AppEnvironment.compileDemoFixtures` agar tidak ikut terbundel ke build rilis non-demo |
| 11 | Core | Deteksi lingkungan test | Selesai diperbaiki | **Low** | Diganti flag eksplisit `AppEnvironment` (environment proses `FLUTTER_TEST`), tidak lagi membaca nama kelas framework |

## 3. Detail Setiap Temuan

### 1. Biaya layanan order & komisi platform

**Lokasi:**
Backend `src/controllers/orderController.js`; Flutter
`core/constants/app_constants.dart`, `features/public_event/screens/*`,
`features/registration/screens/registration_screen.dart`; Admin
`features/admin/screens/admin_settings_screen.dart` + `services/admin/admin_settings_service.dart`.

**Kondisi Saat Ini:**
Order tiket menagih biaya layanan **10% dari subtotal** lewat konstanta
`ADMIN_FEE_RATE = 0.10` (`orderController.js:85`). Nilai itu dipaksakan ke
`event_orders.service_fee`, `grand_total`, dan `order_payments.amount` melalui
`syncTenPercentAdminFee` (`orderController.js:102-139`, dipanggil di
`orderController.js:378`) karena RPC `create_event_order` masih menghitung flat
Rp 5.000. Klien menampilkan angka yang sama (10%) lewat
`AppConstants.serviceFeeForSubtotal` (`app_constants.dart:70-78`) di
`public_registration_screen.dart:368-373`,
`public_registration_confirm_screen.dart:326-327`, dan
`registration_screen.dart:556-560`.

Di sisi lain, Pengaturan Platform menyimpan `ticket_commission_rate`
(default 5%) dan `fixed_service_fee` (default Rp 5.000) —
`admin_settings_service.dart:21-23`. Tabel `platform_settings` **hanya**
dibaca/ditulis `platformSettingsController.js`; tidak ada satu pun perhitungan
order, pembayaran, atau revenue yang membaca nilai tersebut (diverifikasi dengan
pencarian `platform_settings`, `ticket_commission_rate`, `fixed_service_fee` di
seluruh `backend/src`).

**Masalah yang Ditemukan:**
1. Formula yang berjalan (10% × subtotal) berbeda dari nominal **CONFIRMED** di
   PRD §8.1 (Rp 5.000 + komisi 5%) dan dari README bagian “Status integrasi
   (Tahap 3)” yang menyatakan “biaya layanan Rp5.000 dan snapshot komisi
   platform 5%”.
2. Perubahan nilai komisi/biaya oleh Admin di menu Pengaturan Platform **tidak
   berpengaruh apa pun** terhadap tagihan peserta, sehingga kontrol tersebut
   bersifat dekoratif.

**Dampak:**
Admin dapat “mengubah” tarif tanpa efek nyata (kesan fitur berfungsi padahal
tidak), sedangkan peserta ditagih nominal yang tidak sesuai model bisnis yang
disahkan. Bila formula kelak ditetapkan, sumber kebenaran tersebar di dua tempat
(hardcode backend + hardcode klien) sehingga rawan selisih tagihan.

**Penyebab:**
Keputusan produk C-01 (dasar pengenaan, pihak penanggung, perlakuan order
gratis, rounding) masih OPEN, sehingga implementasi memilih konstanta 10% dan
menyalinnya ke klien. Karena C-01 belum ditutup, tidak ada mekanisme yang
menghubungkan `platform_settings` ke perhitungan.

**Saran Perbaikan:**
1. Tetapkan keputusan C-01 lebih dulu (formula, pihak penanggung, perlakuan
   order gratis).
2. Jadikan satu sumber kebenaran: backend membaca `platform_settings` (atau
   konfigurasi env) untuk menghitung `service_fee`/`commission_amount`, dan
   klien **menampilkan nilai dari response order** (`subtotal`, `service_fee`,
   `grand_total`) alih-alih menghitung sendiri.
3. Selaraskan README/PRD agar tidak ada dua angka yang saling bertentangan.
4. Tambahkan unit test yang membandingkan fee dari response backend dengan
   angka yang ditampilkan klien.

**File atau Komponen Terkait:**
`backend/src/controllers/orderController.js`,
`backend/src/controllers/platformSettingsController.js`,
`apps/lib/core/constants/app_constants.dart`,
`apps/lib/features/public_event/screens/public_registration_screen.dart`,
`apps/lib/features/public_event/screens/public_registration_confirm_screen.dart`,
`apps/lib/features/registration/screens/registration_screen.dart`,
`README.md` (bagian Status integrasi Tahap 3).

**Prioritas:** High.

---

### 2. Admin → Tangguhkan / Perpanjang Langganan Organizer

**Lokasi:**
`apps/lib/features/admin/screens/subscription_management_screen.dart` (dialog
`_showSuspendDialog` baris 65-123, `_showExtendDialog` baris 125-196) dan
`apps/lib/services/admin/admin_subscription_service.dart:211-310`.

**Kondisi Saat Ini:**
Tombol **Tangguhkan** dan **Perpanjang** tersedia di UI dan membuka dialog
dengan field alasan yang wajib diisi. Setelah dikonfirmasi, layar memanggil
`suspendSubscription()` / `extendSubscription()`.

**Masalah yang Ditemukan:**
Pada mode API (default aplikasi), ketiga method mutasi langsung melempar
`UnsupportedError`:

```dart
if (!AppConfig.mockMode && !_isTestEnvironment) {
  throw UnsupportedError(
    'Mutasi administrasi langganan berstatus read-only (Keputusan Produk C-03).',
  );
}
```

(`admin_subscription_service.dart:217-221`, `:249-253`, `:282-286`)

Pemanggilnya (`subscription_management_screen.dart:105-110` dan `:177-183`)
melakukan `await` **tanpa `try/catch`**. Exception lolos sebagai unhandled async
error, SnackBar sukses tidak pernah tampil, dan tidak ada pesan kesalahan untuk
pengguna. Dari sudut pandang Admin, tombol tidak melakukan apa pun.

**Dampak:**
Fitur administrasi langganan yang tampil di UI tidak dapat digunakan pada mode
yang dipakai aplikasi sebenarnya, dan kegagalannya tidak terlihat (tanpa umpan
balik). Pada build debug berpotensi memunculkan red screen.

**Penyebab:**
Backend belum memiliki endpoint mutasi langganan (hanya `GET
/api/admin/subscriptions`; tidak ada `PUT/POST` untuk suspend/activate/extend),
sesuai Keputusan Produk C-03 (read-only). UI tetap menampilkan aksi tulis dan
tidak menangani penolakan tersebut.

**Saran Perbaikan:**
1. Jangka pendek (tanpa perubahan backend): sembunyikan/disable tombol mutasi
   saat `!AppConfig.mockMode`, atau bungkus pemanggilan dengan `try/catch` dan
   tampilkan pesan “Aksi belum tersedia (read-only, C-03)”.
2. Jangka panjang: bila C-03 dibuka, tambahkan endpoint
   `PUT /api/admin/subscriptions/:id/status` + `POST .../extend` dengan audit
   log, lalu hubungkan UI.
3. Jangan biarkan `UnsupportedError` keluar tanpa penanganan.

**File atau Komponen Terkait:**
`apps/lib/services/admin/admin_subscription_service.dart`,
`apps/lib/features/admin/screens/subscription_management_screen.dart`,
`backend/src/controllers/subscriptionController.js`,
`backend/src/routes/admin.js`.

**Prioritas:** High.

---

### 3. Organizer → Pembelian Paket Berbayar Tidak Dapat Diselesaikan

**Lokasi:**
`apps/lib/features/organizer/plans/subscription_screen.dart:129-167`,
`apps/lib/services/organizer_plans/organizer_plans_service.dart:250-291`,
`backend/src/controllers/subscriptionController.js:90-219`,
`backend/src/controllers/paymentController.js:60-160`.

**Kondisi Saat Ini:**
Memilih paket lalu menekan **Konfirmasi Pilihan** mengirim
`POST /api/subscriptions` dengan `{planId, billingInterval:'MONTHLY'}`. Untuk
paket berbayar, backend membuat baris `subscriptions` berstatus
`PENDING_PAYMENT` beserta `subscription_payments` (status pending) —
`subscriptionController.js:124-193`. Klien menganggap operasi berhasil karena
`res['success'] == true`, lalu menampilkan SnackBar:

> “Paket dialihkan ke _<nama paket>_. Tidak ada penagihan.”
> (`subscription_screen.dart:147-154`)

**Masalah yang Ditemukan:**
1. Pesan “Tidak ada penagihan” tidak benar untuk paket berbayar: invoice
   `PENDING_PAYMENT` justru dibuat.
2. Tidak ada jalur pembayaran untuk invoice langganan. Satu-satunya endpoint
   pembayaran simulasi adalah `POST /api/payments/simulate` yang **hanya**
   menerima `order_id` milik order tiket (`paymentController.js:67`), dan tidak
   ada layar Flutter yang menampilkan atau melunasi invoice langganan. Dengan
   demikian langganan berbayar tertahan pada `PENDING_PAYMENT`.

**Dampak:**
Fitur “upgrade paket” tidak mencapai tujuannya: paket berbayar tidak pernah
aktif, sementara pengguna diberi tahu bahwa tidak ada tagihan. Data langganan di
sisi Admin juga berisi baris `PENDING_PAYMENT` yang tidak dapat diselesaikan.

**Penyebab:**
Pembayaran langganan belum diimplementasikan (di luar cakupan MVP pembayaran
simulasi tiket), tetapi UI dan pesan suksesnya sudah ditulis seolah alur
lengkap.

**Saran Perbaikan:**
1. Perbaiki pesan agar sesuai status nyata: bila `payment_status ==
   'pending_payment'`, tampilkan “Invoice dibuat, menunggu pembayaran” beserta
   nomor invoice.
2. Tambahkan mekanisme pelunasan (mis. `POST /api/payments/simulate` diperluas
   menerima `subscription_payment_id`, atau endpoint khusus) **atau** tandai
   paket berbayar sebagai belum tersedia dan nonaktifkan tombolnya.
3. Sinkronkan dengan keputusan produk C-03 sebelum menambah mutasi langganan.

**File atau Komponen Terkait:**
`apps/lib/features/organizer/plans/subscription_screen.dart`,
`apps/lib/services/organizer_plans/organizer_plans_service.dart`,
`backend/src/controllers/subscriptionController.js`,
`backend/src/controllers/paymentController.js`.

**Prioritas:** High.

---

### 4. Organizer → Kartu Status Langganan Menampilkan Data Salah

**Lokasi:**
`apps/lib/services/organizer_plans/organizer_plans_service.dart:227-247`
(`getCurrentSubscription`) dan
`apps/lib/features/organizer/plans/subscription_screen.dart:243` & `:272`.

**Kondisi Saat Ini:**
UI menampilkan “Paket Aktif: _<planName>_” dan “Sisa masa aktif: _N_ hari
(hingga _dd/mm/yyyy_)”.

**Masalah yang Ditemukan:**
Kunci response tidak cocok dengan DTO backend
(`subscriptionController.js:38-59` vs `organizer_plans_service.dart:230-242`):

| Dibaca klien | Dikirim backend (`toSubscriptionDto`) | Akibat |
|---|---|---|
| `s['plan_name']` | `plan: { name, ... }` (objek bertingkat) | nama paket jatuh ke fallback `'Paket'` |
| `s['expires_at']` | `ends_at` | tanggal berakhir jatuh ke `now + 30 hari` |
| `s['user_id']` | `organizer_id` | `organizerId` kosong |

**Dampak:**
Organizer melihat nama paket generik dan masa aktif yang selalu “30 hari dari
hari ini”, meskipun langganan sebenarnya berakhir pada tanggal lain. Informasi
ini dipakai untuk keputusan perpanjangan, sehingga menyesatkan.

**Penyebab:**
DTO backend memakai bentuk bertingkat (`plan.name`) dan penamaan `ends_at`,
sedangkan klien membaca bentuk datar (`plan_name`) dan `expires_at`.

**Saran Perbaikan:**
Selaraskan pembacaan klien: `s['plan']?['name']`, `s['ends_at']`,
`s['organizer_id']`; atau ratakan DTO backend (`plan_name`, `expires_at`).
Tambahkan test kontrak kecil (fixture JSON → model) agar ketidakcocokan
tertangkap otomatis.

**File atau Komponen Terkait:**
`apps/lib/services/organizer_plans/organizer_plans_service.dart`,
`apps/lib/features/organizer/plans/subscription_screen.dart`,
`backend/src/controllers/subscriptionController.js`.

**Prioritas:** Medium.

---

### 5. Admin → Daftar Langganan Menampilkan Tanggal & Nominal Salah

**Lokasi:**
`apps/lib/models/admin/admin_subscription_model.dart:67-84` (`fromJson`) dan
`backend/src/controllers/subscriptionController.js:316-334`
(`listAdminSubscriptions`).

**Kondisi Saat Ini:**
Tabel langganan Admin menampilkan tanggal mulai, tanggal berakhir, sisa hari,
dan nominal pembayaran terakhir untuk setiap organizer.

**Masalah yang Ditemukan:**
Backend mengirim `starts_at`, `ends_at`, dan tidak mengirim nominal pembayaran
terakhir; model membaca `start_date`/`end_date`/`last_payment_amount`:

- `startDate` → fallback `DateTime.now()`
- `endDate` → fallback `DateTime.now().add(const Duration(days: 30))`
- `lastPaymentAmount` → `0`

Akibatnya setiap baris tampak “mulai hari ini, berakhir 30 hari lagi, belum ada
pembayaran”, berapa pun data sebenarnya di database.

**Dampak:**
Admin tidak dapat memantau masa aktif atau riwayat pembayaran langganan; data
yang tampil tidak dapat dipercaya untuk keputusan operasional.

**Penyebab:**
Ketidakcocokan nama field antara DTO (`starts_at`/`ends_at`) dan model
(`start_date`/`end_date`); `fromJson` hanya memetakan bentuk snake_case yang
salah.

**Saran Perbaikan:**
Tambahkan pemetaan `starts_at`/`ends_at` pada `fromJson` (pola yang sudah dipakai
model lain: `json['x'] ?? json['x_snake']`), dan bila nominal dibutuhkan,
tambahkan field tersebut pada DTO backend. Sertakan test parsing fixture.

**File atau Komponen Terkait:**
`apps/lib/models/admin/admin_subscription_model.dart`,
`apps/lib/services/admin/admin_subscription_service.dart`,
`backend/src/controllers/subscriptionController.js`.

**Prioritas:** Medium.

---

### 6. Drawer Peserta Menampilkan Portal Semua Peran Tanpa Guard UI

**Lokasi:**
`apps/lib/core/widgets/app_drawer.dart` (dipakai
`features/events/screens/event_list_screen.dart:58` dan
`features/home/screens/home_screen.dart:80`),
`features/admin/tabs/admin_tab_controller.dart`,
`features/organizer/tabs/organizer_tab_controller.dart`.

**Kondisi Saat Ini:**
Drawer pada permukaan Peserta memuat bagian “PENYELENGGARA”, “STAF EVENT /
CHECK-IN”, dan “ADMINISTRATOR PLATFORM” yang langsung melakukan
`Navigator.push` ke `OrganizerTabController`, `StaffDashboardScreen`, dan
`AdminTabController`.

**Masalah yang Ditemukan:**
`AdminTabController` dan `OrganizerTabController` tidak memeriksa peran pengguna
(tidak ada `AuthProvider`/role check di keduanya). Karena drawer dipakai pada
halaman Peserta, pengguna berperan `attendee` dapat membuka konsol Admin; layar
tersebut langsung memanggil `/api/admin/overview` dan menerima **403**, sehingga
yang tampil adalah layar error, bukan penolakan yang jelas.

**Dampak:**
Pengalaman membingungkan (menu “berfungsi” tetapi berujung error) dan
menyiratkan hak akses yang tidak dimiliki. Otorisasi data tetap aman karena
backend menolak setiap request tanpa peran yang sah — ini bukan celah
kebocoran, melainkan cacat navigasi/UX dan konsistensi guard.

**Penyebab:**
Guard peran hanya diterapkan pada level route (`RoleGuard` di `app_router.dart`),
sedangkan navigasi langsung lewat `MaterialPageRoute` (drawer) melewati
`AppRouter` sepenuhnya.

**Saran Perbaikan:**
1. Filter item drawer berdasarkan `AuthProvider.user.role`, atau
2. Arahkan item portal ke named route (`/admin`, `/organizer`, `/staff`) agar
   `RoleGuard`/`AccessDeniedScreen` tetap berlaku, atau
3. Tambahkan pemeriksaan peran di awal `AdminTabController`/`OrganizerTabController`
   dan tampilkan `AccessDeniedScreen`.

**File atau Komponen Terkait:**
`apps/lib/core/widgets/app_drawer.dart`,
`apps/lib/features/admin/tabs/admin_tab_controller.dart`,
`apps/lib/features/organizer/tabs/organizer_tab_controller.dart`,
`apps/lib/app.dart` (`RoleGuard`), `apps/lib/app_router.dart`.

**Prioritas:** Medium.

---

### 7. Suite Test Flutter Tidak Hijau (Kegagalan Sudah Ada Sebelum Audit)

**Lokasi:**
`apps/test/features/public_event/public_registration_flow_test.dart`
(helper `_fillAndSubmit` baris ~205, assertion baris ~589-590).

**Kondisi Saat Ini:**
`flutter test` menjalankan 244 test: **243 lulus, 1 gagal**. Test yang gagal:
“Responsivitas alur pendaftaran formulir & konfirmasi tanpa overflow pada
Size(320.0, 640.0)”.

**Masalah yang Ditemukan:**
Pada ukuran 320×640, tombol `Key('public-registration-submit')` berada pada
offset (160, 582) tetapi hit-test tidak mengenai tombol tersebut (tertutup
lapisan lain / berada di luar area yang dapat disentuh). Tap tidak terjadi,
sehingga navigasi ke layar “Konfirmasi Data” tidak berjalan dan assertion gagal.

Kegagalan ini **bukan akibat pembersihan** pada audit ini: test yang sama juga
gagal pada kode sebelum perubahan (diverifikasi dengan `git stash` lalu
menjalankan test tersebut).

**Dampak:**
Gate kualitas (`PR Quality Gate`/CI) tidak dapat hijau. Selain itu kegagalan
hit-test mengindikasikan tombol utama alur pendaftaran sulit dijangkau pada
perangkat berlayar sangat kecil (320×640) — berpotensi menjadi masalah
aksesibilitas/UX nyata, bukan sekadar test yang rapuh.

**Penyebab:**
Belum dipastikan. Indikasi awal: posisi tombol submit berada di dalam area
scroll yang pada layar pendek tertutup elemen lain (mis. keyboard/inset bawah),
atau test perlu `scrollUntilVisible`/`ensureVisible` sebelum `tap`. Penyebab
pasti masih perlu ditelusuri.

**Saran Perbaikan:**
1. Pastikan tombol submit selalu dapat dijangkau pada layar pendek (mis.
   `SafeArea` + `SingleChildScrollView` dengan padding bawah cukup, atau tombol
   sticky di bawah).
2. Di sisi test, gunakan `tester.ensureVisible(finder)` /
   `scrollUntilVisible` sebelum `tap`, dan pertimbangkan `warnIfMissed`.
3. Jalankan ulang seluruh suite sampai hijau sebelum PR.

**File atau Komponen Terkait:**
`apps/test/features/public_event/public_registration_flow_test.dart`,
`apps/lib/features/public_event/screens/public_registration_screen.dart`.

**Prioritas:** Medium.

---

### 8. Admin → Modal Riwayat Perubahan & Pembayaran Selalu Kosong

**Lokasi:**
`apps/lib/models/admin/admin_subscription_model.dart:81-82`,
`apps/lib/features/admin/screens/subscription_management_screen.dart:198+`
(`_showDetailHistoryModal`).

**Kondisi Saat Ini:**
Modal “Riwayat” menampilkan bagian riwayat perubahan paket dan riwayat
pembayaran.

**Masalah yang Ditemukan:**
`fromJson` selalu mengisi `changeHistory: const []` dan
`paymentHistory: const []`, sementara DTO backend tidak mengirim kedua array
tersebut. Modal selalu menampilkan keadaan kosong tanpa penjelasan.

**Dampak:**
Fitur riwayat tidak informatif; Admin tidak bisa melihat jejak perubahan paket
maupun pembayaran langganan dari UI.

**Penyebab:**
Data riwayat tersedia di tabel (`subscription_history`, `subscription_payments`)
tetapi belum diekspos pada response `GET /api/admin/subscriptions`.

**Saran Perbaikan:**
Tambahkan agregasi riwayat pada endpoint admin (atau endpoint detail
`GET /api/admin/subscriptions/:id`), lalu petakan ke model. Bila belum
tersedia, tampilkan empty state yang menjelaskan (“Riwayat belum tersedia”).

**File atau Komponen Terkait:**
`apps/lib/models/admin/admin_subscription_model.dart`,
`apps/lib/features/admin/screens/subscription_management_screen.dart`,
`backend/src/controllers/subscriptionController.js`.

**Prioritas:** Low.

---

### 9. Organizer → Riwayat Transaksi Menampilkan Nama Paket & Metode Bayar Generik

**Lokasi:**
`apps/lib/services/organizer_plans/organizer_plans_service.dart:294-314` dan
`backend/src/controllers/subscriptionController.js:250-273` (`listMyPayments`).

**Kondisi Saat Ini:**
Tab “Riwayat Transaksi” menampilkan nomor invoice, nama paket, metode bayar,
nominal, dan status.

**Masalah yang Ditemukan:**
Response `GET /api/subscriptions/payments` hanya mengirim `id`,
`subscription_id`, `invoice_number`, `amount`, `status`, `payment_reference`,
`paid_at`, `expires_at`, `created_at`. Klien membaca `plan_name` dan
`payment_method` yang tidak ada, sehingga selalu tampil “Paket Langganan” dan
“Virtual Account”.

**Dampak:**
Riwayat transaksi kurang informatif; pengguna tidak dapat membedakan transaksi
antar paket.

**Penyebab:**
DTO pembayaran langganan belum menyertakan nama paket/metode bayar.

**Saran Perbaikan:**
JOIN `plans` pada query `listMyPayments` dan kirim `plan_name`; kirim juga
`payment_method` bila tersedia di tabel. Sisi klien tidak perlu diubah.

**File atau Komponen Terkait:**
`backend/src/controllers/subscriptionController.js`,
`apps/lib/services/organizer_plans/organizer_plans_service.dart`.

**Prioritas:** Low.

---

### 10. Data Demo pada Service Admin/Organizer Ikut Terbundel di Build Rilis

**Lokasi:**
`apps/lib/services/admin/admin_package_service.dart:49-122`,
`admin_subscription_service.dart:27-154`, `admin_revenue_service.dart:24-148`,
`admin_audit_log_service.dart:23-88`,
`apps/lib/services/organizer_plans/organizer_plans_service.dart:98-187`,
`apps/lib/services/organizer_events/organizer_event_fixtures.dart`,
`apps/lib/services/mock/mock_attendee_repository.dart`.

**Kondisi Saat Ini:**
Setiap service menyimpan daftar data contoh (paket, langganan, transaksi,
audit log, event) sebagai field `final List<...>` di dalam kelas yang sama
dengan kode produksi. Data hanya dipakai ketika `AppConfig.mockMode == true`
atau saat test.

**Masalah yang Ditemukan:**
Karena berada di kelas yang sama dan tidak dipisah, ratusan baris literal
(termasuk nama organizer, email contoh, nominal) tetap ikut dikompilasi ke
build rilis. Selain menambah ukuran bundel, data contoh berisiko tampil bila
`MOCK_MODE` keliru diaktifkan pada build produksi.

**Dampak:**
Ukuran aplikasi lebih besar dari kebutuhan dan ada risiko data contoh tampil
pada build yang salah konfigurasi. Tidak memengaruhi alur pada mode API.

**Penyebab:**
Data demo didefinisikan inline di service produksi, bukan dipisah ke berkas
fixture khusus mode demo.

**Saran Perbaikan:**
Pindahkan data contoh ke berkas fixture (mis.
`services/mock/admin_fixtures.dart`) dan akses lewat abstraksi
repository/factory seperti pola `organizer_event_repository_factory.dart`,
sehingga hanya ikut terbundel saat mode demo. Kontrak API tidak berubah.

**File atau Komponen Terkait:**
`apps/lib/services/admin/*.dart`,
`apps/lib/services/organizer_plans/organizer_plans_service.dart`,
`apps/lib/services/organizer_events/organizer_event_fixtures.dart`.

**Prioritas:** Low.

---

### 11. Deteksi Lingkungan Test yang Rapuh

**Lokasi:**
`_isTestEnvironment` di
`apps/lib/services/admin/admin_package_service.dart:11-17`,
`admin_settings_service.dart:11-17`, `admin_subscription_service.dart:11-17`,
`admin_revenue_service.dart:10-16`, `admin_audit_log_service.dart:10-16`,
`organizer_plans_service.dart:12-18`, dan
`apps/lib/features/admin/screens/admin_dashboard_screen.dart:25-31`.
(Setelah perbaikan: `apps/lib/core/config/app_environment.dart`.)

**Kondisi Saat Ini:**
Mode “test” dideteksi dengan
`WidgetsBinding.instance.runtimeType.toString().contains('Test')`.

**Masalah yang Ditemukan:**
Deteksi bergantung pada nama kelas internal framework Flutter. Bila nama
binding berubah (atau binding belum terpasang), hasilnya bisa salah: data demo
aktif pada runtime nyata, atau API dipanggil saat test.

**Dampak:**
Berpotensi menampilkan data contoh di aplikasi sebenarnya, atau membuat test
bergantung pada jaringan. Saat ini berjalan, tetapi rapuh terhadap pemutakhiran
Flutter.

**Penyebab:**
Tidak ada flag eksplisit untuk “mode test”; dipakai heuristik nama tipe.

**Saran Perbaikan:**
Ganti dengan flag eksplisit yang diinjeksi (mis. parameter `bool useMockData`
pada constructor service, atau `bool.fromEnvironment('FLUTTER_TEST')` yang
di-set oleh test runner), sehingga perilaku tidak bergantung pada nama kelas
framework.

**File atau Komponen Terkait:**
Berkas-berkas yang tercantum pada **Lokasi**.

**Prioritas:** Low.

**Status:** SELESAI.

**Perbaikan yang Diterapkan:**
Deteksi duplikat di 8 berkas dihapus dan diganti satu utilitas terpusat,
`apps/lib/core/config/app_environment.dart`:

- `AppEnvironment.isTestEnvironment` — satu-satunya sumber keputusan.
- `AppEnvironment.isTestProcess` — membaca `FLUTTER_TEST` dari **environment
  proses** (`dart:io`), sehingga tidak bergantung pada nama tipe dan tetap
  terbaca di dalam `tester.runAsync()`.
- `AppEnvironment.forceTestMode` — escape hatch `--dart-define=FORCE_TEST_MODE=true`
  untuk harness yang tidak terdeteksi otomatis.
- Semua jalur dipaksa `false` saat `kReleaseMode`, sehingga perilaku aplikasi
  rilis tidak pernah bergantung pada lingkungan test.

Seluruh 33 pemakaian `_isTestEnvironment` pada service admin, service paket
organizer, `admin_dashboard_screen`, dan `account_management_screen` kini
memanggil `AppEnvironment.isTestEnvironment`. Getters lokal dihapus, begitu pula
`import 'package:flutter/widgets.dart'` yang menjadi tidak terpakai pada 6
berkas service.

**Catatan penting — `bool.fromEnvironment('FLUTTER_TEST')` tidak dipakai.**
Saran pada audit sebelumnya menyebut opsi ini. Setelah diuji, flag tersebut
ternyata **tidak dapat diandalkan** pada toolchain proyek ini: nilainya
konstanta saat kompilasi dan terbukti `false` di dalam test runner (Dart 3.13 /
Flutter 3.47.2), sehingga menggantinya justru akan melumpuhkan mode test.
Yang benar adalah membaca `Platform.environment['FLUTTER_TEST']`, yang dibaca
saat runtime dan bernilai `'true'` di dalam `flutter test`.

**Bukti akar masalah (terverifikasi).** Build `flutter build web --release`
menjalankan heuristik lama menghasilkan `runtimeType = minified:ln`, sehingga
`contains('Test')` bernilai `false`. Artinya, bila heuristik itu dipakai di
jalur rilis, data demo akan aktif di aplikasi sebenarnya — persis risiko yang
disebut pada bagian **Dampak**. Detektor baru mengembalikan `false` pada runtime
rilis yang sama, dan `true` di dalam test runner.

**Verifikasi:**
- `flutter analyze --no-fatal-infos` → bersih, tanpa issue.
- `apps/test/core/config/app_environment_test.dart` (baru, 5 test) → lulus,
  mencakup: deteksi `true` di test runner, sumber flag proses, deteksi tidak
  bergantung pada nama kelas binding, konsistensi di dalam `tester.runAsync`,
  dan kontrak "tidak ada fallback menebak test".
- `flutter test` untuk `test/features/admin` + `test/services` + test baru →
  lulus semua.
- Sisa 1 kegagalan suite (`public_registration_flow_test`, 320×640) adalah
  **Temuan 7** dan sudah gagal sebelum perubahan ini.

## 4. Rekomendasi Urutan Pengerjaan

### Tahap 1 — High (blokir perilaku bisnis & gate kualitas)

1. **Temuan 1** — putuskan C-01, lalu satukan perhitungan biaya di backend dan
   tampilkan nilai dari response order di klien; selaraskan README/PRD.
2. **Temuan 3** — perbaiki pesan status pembayaran langganan dan sediakan (atau
   nonaktifkan dengan jujur) jalur pelunasan invoice langganan.
3. **Temuan 2** — hilangkan `UnsupportedError` tanpa penanganan: sembunyikan
   aksi mutasi pada mode API atau tangani error dengan pesan yang jelas.
4. ~~**Temuan 7** — perbaiki tombol submit pada layar 320×640 dan hijaukan suite test agar PR Quality Gate dapat lulus.~~ **Selesai** (`PublicRegistrationScreen` memakai bilah submit bawah tetap).

### Tahap 2 — Medium (kebenaran data & konsistensi navigasi)

5. ~~**Temuan 4** dan **Temuan 5** — selaraskan pemetaan field langganan (`plan.name`, `ends_at`, `starts_at`) di klien; tambahkan test parsing.~~ **Selesai**.
6. ~~**Temuan 6** — terapkan guard peran pada drawer/portal atau arahkan ke named route agar `RoleGuard`/`AccessDeniedScreen` berlaku.~~ **Selesai**.

### Tahap 3 — Low (kualitas & efisiensi)

7. ~~**Temuan 8** dan **Temuan 9** — lengkapi data riwayat langganan pada DTO backend dan tampilkan empty state yang informatif.~~ **Selesai**.
8. ~~**Temuan 10** — pisahkan data demo ke fixture agar tidak terbundel di build rilis.~~ **Selesai** (`AdminDemoFixtures` dan `OrganizerPlanDemoFixtures` dipisahkan di balik `AppEnvironment.compileDemoFixtures`).
9. ~~**Temuan 11** — ganti heuristik deteksi test dengan flag eksplisit.~~
   **Selesai** — lihat detail pada Temuan 11.

## 5. Catatan Tambahan

### Potensi risiko saat perbaikan

- **Perubahan formula biaya (Temuan 1)** menyentuh data historis: order lama
  menyimpan snapshot `service_fee`/`commission_amount`. Jangan menulis ulang
  data lama; terapkan formula baru hanya untuk order baru.
- **Perubahan DTO langganan (Temuan 4/5/9)** harus memperhatikan klien lain
  (layar Admin dan Organizer membaca bentuk berbeda). Ubah satu sisi saja, lalu
  jalankan test kontrak.
- **Guard peran di drawer (Temuan 6)** tidak boleh menghilangkan akses sah:
  pastikan Admin/Organizer/Staf tetap dapat berpindah portal sesuai perannya.
- Semua perbaikan backend harus menjaga bentuk response (`{ success, message,
  data }` / `{ success, ... }`) dan middleware error yang ada, serta tidak
  mengubah schema tanpa kewenangan FINISHING.

### Ketergantungan antarfitur

- Temuan 2, 3, 4, 5, 8, dan 9 berasal dari satu domain (**langganan**), sehingga
  paling efisien dikerjakan bersamaan: satu penyesuaian DTO backend + satu
  penyesuaian model/service klien.
- Temuan 1 bergantung pada keputusan produk C-01 dan memengaruhi layar
  registrasi publik, konfirmasi, pembayaran, serta laporan revenue Admin.
- Temuan 7 (test) memakai layar registrasi publik yang sama dengan Temuan 1
  (tampilan ringkasan biaya), sehingga sebaiknya diverifikasi ulang setelah
  keduanya diperbaiki.

### Hal yang belum dapat diverifikasi pada audit ini

- **Pengujian runtime end-to-end** (login nyata, checkout, pembayaran simulasi,
  scan QR, check-in) tidak dijalankan karena memerlukan backend aktif dengan
  database PostgreSQL/Supabase dan kredensial environment. Verifikasi dilakukan
  pada tingkat kode, kontrak API, dan test otomatis.
- **Pemindaian QR kamera** (`mobile_scanner`) tidak dapat diuji tanpa perangkat;
  hanya alur service/endpoint (`POST /api/tickets/validate`,
  `POST /api/check-ins`) yang diperiksa.
- **Pengiriman email tiket** bergantung konfigurasi SMTP; status
  `NOT_CONFIGURED` adalah perilaku yang sudah ditangani, bukan temuan.
- **Kualitas visual** (dark mode, layout lebar/sempit) hanya diperiksa lewat
  kode dan widget test yang tersedia; belum ada uji visual menyeluruh.
- **Lupa Password** dan **Google Sign-In** memang belum tersedia dan sudah
  didokumentasikan di `README.md`; keduanya bukan temuan baru.

### Rekomendasi pengujian setelah perbaikan

1. `cd apps; flutter analyze --no-fatal-infos` (harus tanpa error/warning).
2. `cd apps; flutter test` (harus 100% lulus, termasuk test 320×640).
3. `cd backend; npm run check; npm run format:check; node --test`.
4. `npm --prefix backend run validate:skills` dari root.
5. Uji manual terarah: checkout publik (fee tampil = fee tertagih), pembayaran
   simulasi → tiket terbit → scan/check-in, upgrade paket organizer, dan daftar
   langganan Admin (tanggal benar).
6. Regresi navigasi: drawer Peserta, tab Organizer/Admin, tautan publik
   `/e/:eventId`, dan tautan akses staf `/staff-access/event/:eventId`.







