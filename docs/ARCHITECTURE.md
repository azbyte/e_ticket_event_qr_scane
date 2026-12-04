# Arsitektur dan panduan pengembangan

## Kondisi aktual

Repository berisi aplikasi Flutter di `apps/` dan API Node.js di `backend/`.
Flutter menargetkan Android/Web, menggunakan Provider, HTTP, secure storage, dan
API backend secara default (`MOCK_MODE=true` untuk demo/mock eksplisit). Backend
menggunakan JavaScript CommonJS, Express 4, JWT, koneksi PostgreSQL langsung
(`pg`), validasi `express-validator`, serta QR generator. Struktur backend aktual
berada di `backend/src/{config,controllers,middleware,models,routes,services,utils,validators}`.

Alur umum API adalah routes → middleware (auth/role/validation) → controllers →
services/models → PostgreSQL (`src/config/db.js`). Sumber schema yang ditetapkan
adalah `backend/prisma/schema.prisma`, dan migration Prisma berada di
`backend/prisma/migrations/`. SQL legacy berada di
`backend/prisma/legacy-migrations/` — di luar `migrations/` karena Prisma
memperlakukan setiap subfolder `migrations/` sebagai migration yang dijalankan.
SQL legacy dipertahankan untuk fungsi/riwayat tertentu; ini bukan baseline schema
pengganti dan tidak boleh dijalankan/dihapus tanpa rekonsiliasi serta otorisasi
FINISHING. Saat diperlukan, dokumentasikan fungsi/status migration legacy
berdasarkan pemeriksaan yang aman. Verifikasi schema lokal dengan `node
backend/scripts/audit-db.js` dan `npx prisma migrate status`. README backend
memuat ringkasan endpoint; kode dan migration tetap menjadi sumber kebenaran.

Flutter mengorganisasi kode di `apps/lib/` menjadi `core`, `features`, `models`,
`providers`, dan `services`. UI menggunakan tema/material yang telah ada.
Mode demo dan API tetap terpisah. Tidak semua modul saat ini sudah memiliki
endpoint backend; API mode harus menampilkan error, bukan memakai data mock
sebagai fallback.

### Autentikasi dan pesan error login

- `POST /api/auth/login` menerima `email` **atau** `username` plus `password`.
  Kegagalan kredensial mengembalikan HTTP 401 dengan bentuk
  `{ success: false, code, message }`:
  - `ACCOUNT_NOT_FOUND` — email/username tidak terdaftar,
  - `INVALID_PASSWORD` — akun ada tetapi password tidak cocok,
  - `ACCOUNT_DISABLED` — akun dinonaktifkan (`profiles.disabled_at` terisi).
- `ApiClient` meneruskan `code` ke `AuthException.code`; `AuthProvider`
  memetakannya menjadi `AuthErrorField` (`identity`, `password`, `form`) beserta
  pesan Indonesia (`Akun tidak ditemukan.`, `Password salah.`).
- `LoginScreen` menampilkan kegagalan login pada **dua jalur sekaligus** agar
  tidak pernah "tidak terjadi apa-apa":
  1. `AuthTextField.forceErrorText` → teks merah langsung di bawah field yang
     salah. Properti ini dirender `FormField` tanpa bergantung pada
     `Form.validate()`/`autovalidateMode`, sehingga pesan tetap muncul walau
     isian diisi lewat autofill/paste (yang tidak menandai interaksi Form).
  2. `AuthErrorBanner` di atas tombol `Masuk` untuk **setiap** kegagalan
     (field maupun umum).
- Validasi isian login memakai `AutovalidateMode.disabled` sampai tombol `Masuk`
  ditekan; setelah percobaan pertama pesan diperbarui saat isian diubah, dan
  pesan error server pada satu field dihapus begitu field itu diedit.
- Pesan backend lama (`Invalid credentials`) dipetakan ke
  `Email/username atau password salah.` karena field yang salah tidak dapat
  dipastikan.

### Edit username penyelenggara (dan peran lain)

- `PUT /api/auth/me` menerima `name`, `avatar_url`, dan **`username`**. Username
  hanya diproses bila field itu dikirim, sehingga pemanggil lama yang hanya
  mengirim `name` tetap kompatibel.
- Aturan username (sama di server `utils/validators.js` dan klien
  `ProfileEditScreen`): 3–40 karakter, huruf/angka/`.`, `_`, `-`, tidak boleh
  hanya angka. Server menormalkan ke huruf kecil dan memangkas spasi tepi.
  Pelanggaran → HTTP 400 dengan pesan Indonesia; username yang sudah dipakai
  pengguna lain → HTTP 409 `Username sudah dipakai pengguna lain.` (constraint
  unik `profiles.username`).
- `authMiddleware` ikut memuat `username` ke `req.user` agar controller dapat
  melewati validasi bila nilai tidak berubah. Username dipakai login, jadi
  perubahan langsung berlaku untuk login berikutnya tanpa mengubah token aktif.
- Klien: `AuthService.updateProfile(name, username?)` mengirim username hanya
  bila berubah; `UserModel.copyWith` kini mendukung `username` sehingga state
  `AuthProvider` ikut diperbarui setelah simpan.

### Penyederhanaan UI: tanpa tombol refresh manual & tanpa kotak info statis

- Seluruh tombol refresh manual pada AppBar dihapus (Dashboard, Event Saya,
  Scan QR, Profil-adjacent screens, detail publik, notifikasi, check-in, seluruh
  layar Admin, dan Dashboard Staf). Tombol notifikasi serta aksinya tetap ada.
- Pembaruan data tetap berjalan lewat pemuatan otomatis saat halaman dibuka,
  pemanggilan ulang setelah aksi pengguna berhasil, dan pull-to-refresh
  (`RefreshIndicator`) pada layar yang memang memilikinya.
- Tombol retry pada state error/empty ("Coba lagi"/"Muat ulang") **tidak**
  dihapus karena merupakan jalur pemulihan kegagalan, bukan tombol refresh
  manual pada AppBar.
- Kotak informasi statis pada Detail Event dihapus: banner Ringkasan (catatan
  mode demo/validasi status), banner "Perubahan penting pada event yang sudah
  tayang", catatan "Batas waktu pembayaran ... prototipe", dan banner aturan
  harga/kuota pada tab Tiket. Peringatan yang wajib diketahui pengguna (event
  tidak dapat diubah, catatan validasi/moderator), pesan error, serta empty
  state tetap dipertahankan. Logika tiket gratis/berbayar dan validasinya tidak
  berubah.
- Baris chip status + aksi pada tab Ringkasan memakai `Wrap`
  (`WrapAlignment.spaceBetween`) agar tidak overflow pada layar sempit atau saat
  ukuran teks diperbesar.

### Halaman awal pendaftaran publik (tautan `/e/{eventId}`)

- `features/public_event/screens/public_event_screen.dart` adalah halaman awal
  yang dilihat calon peserta sebelum mengisi formulir: banner dari `poster_url`
  (gambar yang sama dengan kartu event Dashboard Organizer), chip kategori dan
  format pelaksanaan, judul, penyelenggara, jadwal, lokasi/keterangan daring,
  deskripsi + `public_info`, kategori tiket, serta kartu kontak panitia.
- Poster ditampilkan utuh (`BoxFit.contain`) di atas salinan poster yang
  diburamkan, sehingga rasio gambar terjaga dan tidak terpotong berlebihan.
  Event tanpa poster memakai gradasi identitas sebagai banner alternatif.
- Kontak panitia dibaca **hanya** dari `contact_info` event: email dikenali dari
  pola email, nomor dari pola Indonesia (`08…`, `62…`, `+62…`). Email membuka
  `mailto:`, nomor seluler membuka `wa.me`, nomor lain membuka `tel:`. Bila tidak
  ada email/nomor, teks kontak ditampilkan apa adanya; bila `contact_info`
  kosong, kartu kontak tidak ditampilkan sama sekali (tidak ada data fiktif).
- Tombol `Daftar Sekarang` tetap memanggil
  `Navigator.pushNamed(AppRoutes.publicEventRegisterPath(eventId))`; formulir,
  validasi, dan alur pesanan tidak berubah.
- Bar aksi bawah **tidak** memakai `ResponsivePage`/`LayoutBuilder`: keduanya
  mengisi seluruh tinggi yang tersedia sehingga bar menjadi setinggi layar dan
  body halaman menyusut ke 0 dp (gejala: halaman hanya menampilkan tombol
  daftar). Bar memakai `Align(heightFactor: 1)` dan
  `Column(mainAxisSize: MainAxisSize.min)` agar setinggi isinya.
- Regresi: `apps/test/features/public_event/public_event_screen_test.dart`
  (informasi acara, banner/fallback, kontak opsional, tujuan tombol daftar,
  tiket kosong/habis, dan layout 320/390/768/1440 dp).

### Form registrasi dan data peserta

- `events.attendee_fields` adalah sumber konfigurasi form per event. Form publik
  merender dan memvalidasi field sesuai urutan konfigurasi; jawaban selain nama,
  email, dan telepon disimpan pada `attendees.custom_fields` dalam transaksi
  pembuatan order.
- API daftar peserta menyertakan definisi form event dan jawaban tersimpan.
  Daftar dan ekspor mencakup semua record peserta tersimpan serta menampilkan
  status pembayaran tanpa menyaring peserta yang masih menunggu, gagal, atau
  kedaluwarsa. Field form opsional yang kosong tetap memiliki kolom kosong;
  field lama yang tidak lagi dikonfigurasi tetap dapat dilihat pada daftar,
  tetapi tidak menambah kolom form pada CSV.

### Konsistensi header, notifikasi, dan permukaan halaman Organizer

- Header Dashboard, Scan QR, dan Profil berasal dari satu widget bersama
  `features/organizer/shell/organizer_app_bar.dart` (`OrganizerAppBar`).
  `toolbarHeight` tunggal 60 dp dipakai untuk header brand (wordmark `E Ticket.`)
  maupun halaman turunan (judul + tombol kembali), sehingga posisi vertikal
  ikon notifikasi identik di semua halaman. Sebelumnya Dashboard memakai 44 dp
  (flag `brandHeader`) sementara Scan QR/Profil 60 dp.
- Ketiga tab memakai tampilan header Dashboard: wordmark di kiri, AppBar
  transparan tanpa garis pemisah, dan latar halaman
  `OrganizerPageBackground` (`features/organizer/shell/organizer_page_background.dart`)
  yang dipasang di belakang `Scaffold`. Isi tiap halaman tetap berbeda sesuai
  fungsinya.
- Permukaan kartu memakai token bersama `OrganizerSurface`
  (`features/organizer/shell/organizer_surface.dart`): putih, radius 16 dp,
  shadow dua lapis, serta gutter adaptif 16/24 dp. Kartu event Dashboard yang
  sudah ada memakai token yang sama tanpa perubahan tampilan.
- Badge notifikasi (`OrganizerNotificationBell`) membaca `NotificationProvider`
  yang disediakan di `MyApp` (`MultiProvider`), sumber state yang sama dengan
  halaman daftar notifikasi. Badge disembunyikan saat tidak ada yang belum
  dibaca, menampilkan jumlah sebenarnya (ringkas `99+` di atas 99), menempel
  pada sudut kanan atas glyph ikon, dan ikut berubah saat status baca berubah.
  Sebelumnya angka diambil dari `OrganizerNotificationService.instance.unreadCount`
  yang membaca daftar mock hardcoded (selalu 2) dan tidak reaktif; service
  duplikat itu dihapus.
- Backend mengirim `read_at` (bukan `is_read`). `NotificationService` kini
  menormalkan baris API/mock ke bentuk yang sama (`is_read`, `message`, `type`)
  agar jumlah belum dibaca benar; tanpa normalisasi seluruh baris API terhitung
  belum dibaca.
- `AdminAppBar` memakai `OrganizerNotificationBell` yang sama, sehingga semua
  halaman Admin membuka `NotificationListScreen` melalui `NotificationProvider`
  global dan tetap memakai sumber notifikasi/API yang sama tanpa state duplikat.
- SnackBar aplikasi tetap menyampaikan sukses, validasi, peringatan, dan gagal,
  dengan permukaan abu-abu muda, teks gelap, dan perilaku floating agar tidak
  menjadi bar charcoal panjang.
- Pencarian event Dashboard memakai `OrganizerDashboardMetrics.events` (seluruh
  event milik Organizer, bukan hanya `recent_events` yang dibatasi backend 5
  baris) dan menyaring nama event di memori. Pencarian tidak memanggil endpoint
  tulis dan tidak mengubah data.
- Pemuatan Dashboard mengambil daftar event dan ringkasan operasional secara
  paralel; statistik yang tidak disajikan ulang dari endpoint overview dihitung
  dari hasil tersebut. Endpoint `/organizer/events/summaries` mengagregasi
  seluruh metrik milik Organizer dalam satu query ber-owner-scope, bukan query
  berulang untuk setiap event. Pemuatan Dashboard memiliki batas waktu dan
  pemanggilan ulang selama request aktif digabung; respons dari percobaan lama
  diabaikan setelah timeout atau retry.

### Animasi navigasi

- Navigasi tetap memakai `Navigator` + named routes (`AppRouter.generateRoute`).
  Tidak ada perubahan mekanisme, guard peran, maupun parameter route.
- Seluruh durasi/kurva didefinisikan di `core/navigation/app_motion.dart`
  (`AppMotion`): halaman 280 ms masuk / 240 ms kembali, tab 260 ms, dialog
  200 ms, fade tab `IndexedStack` 180 ms; kurva `easeOutCubic` (masuk),
  `easeInCubic` (keluar), `easeInOutCubic` untuk gerakan dua arah.
- `AppPageTransitionsBuilder` dipasang lewat `ThemeData.pageTransitionsTheme`
  sehingga **semua** `MaterialPageRoute` yang sudah ada (detail event, formulir,
  halaman admin) memakai transisi yang sama: slide 6 % dari kanan + fade, dengan
  halaman lama bergeser 3 % ke kiri. iOS/macOS tetap memakai
  `CupertinoPageTransitionsBuilder` agar gestur geser-untuk-kembali tidak hilang.
- Tab Organizer (`/organizer`, `/organizer/scan`, `/organizer/profile`) memakai
  `appTabRoute` **tanpa transisi level halaman** karena transisi tersebut
  membungkus `Scaffold` beserta `bottomNavigationBar` sehingga bidang hitam
  navigasi ikut bergeser/memudar (terlihat seperti bergetar). Animasi masuk
  dipasang pada isi halaman saja lewat `_TabContentTransition` di
  `OrganizerShell` (fade + geser vertikal 1,5 %, `AppMotion.tabSwitch` 260 ms).
  `OrganizerShell` tetap memanggil `pushReplacementNamed`, sehingga route, guard,
  dan hak akses tidak berubah.
- **Jebakan penting:** `WidgetsApp` memeriksa `MaterialApp.routes` **sebelum**
  `onGenerateRoute`. Route yang terdaftar di `routes` dipaksa memakai
  `MaterialPageRoute` bawaan, sehingga `appTabRoute` tidak pernah dipakai dan
  transisi tema (slide 6 % + fade 280 ms) berlaku untuk **seluruh halaman**,
  termasuk `bottomNavigationBar`. Gejalanya asimetris dan mudah salah didiagnosis:
  hanya arah **menuju** tab yang terdaftar di `routes` yang terlihat bergetar
  (dulu `/organizer` → Dashboard), sedangkan arah sebaliknya normal. Karena itu
  `MyApp.buildStaticRoutes()` hanya boleh berisi `'/'` dan `/admin`; ketiga route
  tab Organizer wajib jatuh ke `AppRouter`. Dijaga oleh
  `test/features/organizer/shell/organizer_tab_route_test.dart` (peta route +
  tipe/durasi route hasil resolusi `MaterialApp`) dan
  `organizer_tab_navigation_test.dart` (rect `NavigationBar` identik di setiap
  frame untuk Scan QR → Dashboard dan Profil → Dashboard).
- Tab Admin tetap memakai `IndexedStack` (state tiap tab dipertahankan); hanya
  pembungkusnya diberi `FadeTransition` yang dipicu `AnimationController` saat
  indeks berubah.
- Dialog memakai `showAppDialog` (`core/navigation/app_dialogs.dart`) yang
  signature-nya identik dengan `showDialog` (fade + scale 0.96→1.0, 200 ms) dan
  tetap mewarisi perilaku `DialogRoute` (barrier, safe area, penangkapan tema).

### Lifecycle event dan tautan publik (Tahap 2, Developer 1)

- Publikasi event tidak lagi menunggu approval Admin. `POST /api/events/:id/publish`
  (alias `POST /api/events/:id/submit-review`) memvalidasi event + kategori tiket
  lewat `backend/src/utils/eventValidation.js`; hasil valid menetapkan
  `status = PUBLISHED`, `is_public = true`, `submitted_at`, dan `public_url`.
  Hasil tidak valid mempertahankan `DRAFT`, `is_public = false`, dan menyimpan
  alasan pada `review_note` (dikembalikan sebagai `validation_errors`).
- `public_url` hanya terisi untuk event `PUBLISHED` (atau `APPROVED` legacy) dan
  `is_public = true`; `APP_PUBLIC_URL` menjadi basis tautan `/e/{eventId}`.
- Undangan panitia memakai `invite_url = {APP_PUBLIC_URL}/invite/{rawToken}`,
  terpisah dari tautan pendaftaran publik.
- Undangan staf berbasis **nama + kode akses** (mekanisme aktif) memakai satu
  tautan akses **per event**: `invite_url = {APP_PUBLIC_URL}/staff-access/event/{eventId}`.
  Nilainya sama untuk seluruh staf event dan **tidak** memberi akses scanner;
  setiap staf memasukkan kode akses unik miliknya pada halaman tersebut dan
  divalidasi backend. Tautan lama per undangan
  (`/staff-access/{invitationId}`) tetap dapat dibuka agar tautan yang sudah
  dibagikan tidak mati, tetapi backend tidak lagi membuatnya.
- Route Flutter `/e/:eventId`, `/e/:eventId/register`, `/e/:eventId/payment/:orderId`,
  `/e/:eventId/ticket/:ticketId`, dan `/registration/:eventId` dapat dibuka guest;
  `/invite/:token` memaksa login lalu kembali ke halaman undangan (alur email
  lama). `/staff-access/event/:eventId`, `/staff-access/:invitationId`, dan
  `/staff-access/scanner` publik di router, tetapi halaman scanner menolak tanpa
  sesi staf yang valid dan backend menolak setiap request tanpa sesi.
- `attendee_fields` event berbentuk array objek
  `{ key, label, type, required, options }` (kompatibel array string legacy) dan
  jawaban peserta disimpan pada `attendees.custom_fields` dalam transaksi order
  yang sama.

### Integrasi Tahap 3 (Developer 1 – FASE 2)

Bagian ini merangkum hasil integrasi lintas modul yang sudah diverifikasi
terhadap API + PostgreSQL nyata.

**Routing dan guard Flutter (`apps/lib/app_router.dart`)**

- `/organizer/events/:id/attendees` meneruskan `eventId` nyata (sebelumnya
  `const AttendeeListScreen()` tanpa event).
- `/organizer/events/:id/orders` tersedia dan meneruskan `eventId`.
- `/staff/scanner` dan `/staff/check-ins` membuka layar scanner/riwayat dengan
  `eventId` bila argumen tersedia; tanpa argumen diarahkan ke dashboard staf
  (pemilihan event), bukan lagi ke dashboard tanpa scanner.
- Konteks membership Organizer berasal dari identitas sesi (`AuthProvider`);
  tidak ada lagi `evt-1001`/`usr-org-001` hardcoded di router. Permission tetap
  divalidasi server (`POST /api/tickets/validate`, `POST /api/check-ins`).

**Navigasi Organizer (`features/organizer/shell/organizer_shell.dart`)**

- Navigasi utama tepat tiga tujuan: Dashboard (`/organizer`), Scan QR
  (`/organizer/scan`), dan Profil (`/organizer/profile`). Mobile memakai
  `NavigationBar` yang dibungkus `ClipPath` (`_CurvedTopNavClipper`): tepi atas
  datar dengan sudut kiri/kanan melengkung (radius 20, tinggi area menu 66 dp,
  ikon 26 dp, label 13 sp, indikator oranye berbentuk stadium) sesuai referensi
  desain — bukan tonjolan kurva di tengah. Bidang navigasi ini berada di luar
  animasi perpindahan tab sehingga posisinya tetap diam; yang berubah hanya
  indikator, ikon, dan label menu aktif. Web/desktop memakai sidebar dengan
  tujuan yang sama. Drawer dan avatar profil pada AppBar dihapus, ikon
  notifikasi dipertahankan.
- Dashboard memakai AppBar bergaya identitas: wordmark `E Ticket.`
  (`core/widgets/brand_wordmark.dart`, dipakai juga oleh header autentikasi)
  di kiri, aksi notifikasi di kanan **tanpa background** (ikon langsung di atas
  latar halaman, area sentuh tetap 44 dp), tinggi 44 dp tanpa divider, dan
  AppBar **transparan** di atas satu dekorasi latar halaman sehingga header
  menyatu dengan konten di bawahnya (tidak ada bidang background terpisah).
  Garis bawah 1 dp dari `AppBarTheme` ditimpa `Border()` pada header ini.
  Tombol refresh manual tidak ditampilkan; data dimuat otomatis dan lewat
  pull-to-refresh.
- Kartu acara dashboard: header gradasi 92 dp berisi badge kategori
  (kiri-atas), badge mode acara (kanan-atas), serta ikon tiket + nama acara
  (kiri-bawah); badan kartu berisi tanggal & lokasi di kiri dengan badge status
  publikasi sejajar di kanan, lalu divider dan baris jumlah tiket/peserta +
  pill `Kelola`. Radius kartu 16, tanpa garis tepi (hanya shadow lembut).
  Pill `Kelola` tingginya 30 dp (teks 13 sp, chevron 15 dp) dan dipusatkan di
  dalam area sentuh 44 dp yang mengisi penuh jarak divider → tepi bawah kartu,
  sehingga jarak atas dan bawah tombol sama tanpa mengubah ukuran kartu.
- Ornamen latar dashboard: `DashboardBackground` memasang
  `DashboardBackgroundPainter` (CustomPainter, `IgnorePointer`) **di belakang
  Scaffold** lewat `OrganizerShell.background`, sehingga glow peach kanan-atas
  (di belakang wordmark dan ikon notifikasi) dan glow hangat kiri-bawah (di
  belakang FAB) menyambung tanpa terpotong batas AppBar. Setiap glow disertai
  ornamen lingkaran samar (tepi tipis) agar karakter bentuk bulat desain asli
  tetap ada; semua opacity rendah sehingga tidak mengganggu keterbacaan maupun
  interaksi.
- `/organizer/scan` menampilkan daftar event milik Organizer dari repository
  backend sebagai titik masuk kamera pemindai; validasi tiket tetap dilakukan
  per event di server (`POST /api/tickets/validate`, `POST /api/check-ins`).
- Halaman turunan (Event Saya, detail event, Tim & Staf, Paket, Bantuan) tidak
  menampilkan bottom navigation dan kembali melalui tombol kembali. Akses Tim &
  Staf berada pada detail event, sedangkan Paket dan Bantuan berada pada tab
  Profil.
- `OrganizerTabController` kini hanya meneruskan ke
  `OrganizerDashboardScreen` agar tidak ada bottom navigation kedua yang
  tumpang tindih.

**Form peserta dinamis**

- `AttendeeFieldBuilder` (`features/organizer/events/widgets/`) menyediakan
  tambah/ubah/hapus/urutkan field, tipe
  `text|textarea|number|date|select|checkbox`, penanda wajib, dan opsi `select`.
- `name` dan `email` bersifat wajib dan tidak dapat dihapus karena keduanya
  kolom tabel `attendees` dan divalidasi server
  (`REQUIRED_ATTENDEE_FIELD_KEYS`).
- Event lama yang hanya menyimpan array string tetap dapat dibuka: fallback
  `OrganizerAttendeeDefaults` menyertakan `name` + `email`.
- Form publik (`public_registration_screen.dart`) merender semua tipe dan
  server mengulang validasi wajib/tipe/opsi sebelum order dibuat.

**Konfirmasi data peserta dan penutupan alur setelah pembayaran**

- Formulir pendaftaran publik **tidak** langsung membuat pesanan. Setelah
  validasi, peserta diarahkan ke halaman konfirmasi
  (`public_registration_confirm_screen.dart`) yang menampilkan nama, alamat
  email, nomor telepon (bila diisi), isian tambahan, serta kategori tiket dan
  harganya. Pertanyaannya eksplisit ("Apakah nama dan email ini sudah benar?")
  karena e-ticket hanya dikirim ke alamat tersebut.
- Tombol **Kembali & Perbaiki Data** menutup halaman konfirmasi sehingga
  formulir tampil lagi dengan seluruh isian utuh dan **tanpa** pesanan yang
  dibuat. Tombol **Ya, Lanjut…** baru memanggil `OrderProvider.createOrder`
  memakai email yang sudah dilihat peserta.
- Kunci idempotensi pesanan dibuat ulang ketika isian berubah (nama/email/
  telepon/isian tambahan). Tanpa ini, memperbaiki email lalu mengirim ulang
  akan mengembalikan pesanan lama dari server — tepat kasus tiket terkirim ke
  email yang salah.
- Setelah pembayaran berhasil (dan juga pada pendaftaran gratis), peserta
  melihat `PaymentStatusScreen` berisi pemberitahuan keberhasilan + status
  pengiriman email nyata. Halaman tiket **tidak** ditawarkan lagi: e-ticket
  hanya lewat email. Setelah hitung mundur 5 detik (dapat ditutup lebih cepat
  lewat tombol), aplikasi memanggil
  `pushNamedAndRemoveUntil('/e/{eventId}')` sehingga riwayat navigasi bersih
  dan peserta kembali ke halaman pendaftaran pertama dari tautan panitia.
- Bila `eventId` tidak diketahui (mis. layar dibuka langsung dari ID pesanan),
  pengalihan otomatis dilewati dan peserta mendapat tombol **Selesai** agar
  tidak terjebak.
- Seluruh layar alur publik memakai `core/widgets/responsive_layout.dart`
  (`ResponsivePage`, `ResponsiveActions`, `ResponsiveLayout.pagePadding`):
  konten dibatasi 760 dp dan dipusatkan di desktop, jarak tepi mengikuti lebar
  layar, tombol aksi dibatasi 420 dp di desktop namun tetap penuh di ponsel,
  dan baris nilai + tombol salin (nomor VA/nominal) turun ke baris sendiri pada
  layar sempit. Status pembayaran dan penerbitan tiket di database tidak
  berubah oleh perubahan tata letak ini.

**Daftar peserta (Detail Event Organizer)**

- Endpoint khusus halaman Detail Event, **terpisah** dari endpoint peserta
  operasional (`/events/:id/attendees`) yang dipakai scanner/daftar peserta:
  - `GET /api/events/:id/registrations?search=&limit=&order=latest|registration`
  - `GET /api/events/:id/registrations/export` (CSV)
- Daftar dan ekspor mengembalikan seluruh peserta yang tersimpan di database;
  status pembayaran ditampilkan sebagai data, bukan filter penghapusan.
- Otorisasi di server (`findOwnedEvent`): Organizer hanya boleh membaca event
  miliknya (`403` untuk event orang lain, `401` tanpa token, `404` bila tidak
  ada); Admin boleh membaca semua event. Frontend tidak menyembunyikan data
  sebagai pengganti otorisasi.
- Pencarian (`search`) dijalankan di database atas **seluruh** peserta event
  (nama atau email, tanpa membedakan huruf besar/kecil), bukan filter lokal
  atas baris yang sedang tampil. Respons memuat `count` (total yang cocok) dan
  `returned` (baris pada respons); layar memakai `limit=3` untuk ringkasan dan
  `limit=50` saat mencari.
- CSV disusun server dari database: `No` memakai urutan pendaftaran stabil;
  setelahnya field dinamis sesuai label dan urutan `events.attendee_fields`,
  disusul jawaban `custom_fields` tersimpan yang sudah tidak ada di konfigurasi
  saat ini (urut alfabetis; key menjadi label agar data lama tetap terbaca),
  lalu `Waktu Pembayaran` dari `order_payments.created_at` dan `Waktu Selesai
  Pembayaran` dari `order_payments.paid_at`. Kolom kategori tiket, harga,
  status, dan waktu pendaftaran dipertahankan setelahnya. Waktu ditulis
  `YYYY-MM-DD HH:mm` (WIB); timestamp pembayaran kosong bila belum tersedia.
  Berkas diawali BOM UTF-8; nama berkas `data_peserta_<nama-event>.csv`.
  Ekspor memuat seluruh peserta tersimpan, bukan hasil pencarian atau hanya
  peserta dengan status PAID.
- CORS mengekspos `Content-Disposition` dan `X-Registration-Count`
  (`backend/src/app.js`) agar Flutter Web dapat memakai nama berkas dari server
  dan menampilkan jumlah baris.
- UI: `OrganizerRegisteredAttendeesSection` pada tab **Ringkasan**, tepat di
  bawah *Staf Panitia* dan sebelum kartu ringkasan lainnya. Menampilkan maksimal
  3 peserta sesuai urutan prioritas status PAID lalu nomor pendaftaran (nama,
  email, field dinamis, kategori tiket, status dan waktu pembayaran/pendaftaran),
  kolom pencarian, tombol **Unduh Data Peserta** (nonaktif bila tidak ada peserta),
  indikator muat, empty state, serta banner kegagalan dengan tombol coba lagi.
  Pada `MOCK_MODE=true` bagian ini hanya menampilkan keterangan bahwa data
  berasal dari database — tidak ada data contoh yang ditampilkan.

**Pengiriman e-ticket (PDF) melalui email**

- Tiket terbit di dalam transaksi order/pembayaran; pengiriman email
  **dijadwalkan**, bukan ditunggu. `src/services/emailQueue.js` menjalankan
  pengiriman pada tick berikutnya (`setImmediate`) dengan penjaga in-flight per
  tiket sehingga respons pendaftaran/pembayaran tidak bergantung pada kecepatan
  SMTP dan tidak ada email ganda. Tidak ada dependensi runtime baru.
- `src/services/emailService.js` menentukan transport dari environment:
  **`brevo`** (SMTP relay Brevo `smtp-relay.brevo.com` port 587 + STARTTLS,
  penyedia aktif), `smtp` (relay generik), `resend` (jalur HTTPS API lama,
  fallback bila SMTP belum diisi), `json` (hanya `NODE_ENV=test`), atau
  `disabled`. `smtpStatus()` memvalidasi `EMAIL_PROVIDER`, `SMTP_PORT`, pasangan
  `SMTP_USER`/`SMTP_PASS`, `EMAIL_FROM`, dan menolak relay non-loopback tanpa
  kredensial — tanpa mencetak nilai rahasia. Kredensial Brevo (`SMTP_USER` login
  SMTP, `SMTP_PASS` SMTP key) hanya dibaca dari environment.
- Kegagalan transport diklasifikasikan per tahap (`dns`, `connect`, `tls`,
  `auth`, `sender`, `send`) dan saran tindakannya ikut disimpan pada
  `last_error`, sehingga penyebab seperti SMTP key salah atau `EMAIL_FROM` belum
  diverifikasi di Brevo tidak tersembunyi.
- Status pengiriman disimpan di `ticket_email_deliveries` dan dibedakan:
  `PENDING` (belum dikirim/antre), `SENDING` (sedang berjalan), `SENT` (diterima
  transport), `FAILED` (+`last_error`), serta `NOT_CONFIGURED` pada respons API.
  Status pembayaran tidak pernah disamakan dengan status pengiriman email.
- **Anti email ganda lintas proses**: sebelum mengirim, `claimDelivery()`
  mengambil klaim atomik per `(ticket_id, recipient)` lewat satu `UPDATE`
  bersyarat + advisory lock. Baris `SENT` tidak pernah diklaim ulang oleh
  pengiriman otomatis (hanya oleh kirim ulang eksplisit setelah cooldown), baris
  `PENDING` dalam masa klaim (`EMAIL_SEND_CLAIM_SECONDS`, default 120 detik)
  dianggap sedang dikirim. Klaim kedaluwarsa otomatis bila proses berhenti di
  tengah jalan, sehingga worker retry dapat mengambil alih tanpa menggandakan
  email. Baris `SENT` juga tidak pernah diturunkan menjadi `FAILED`.
- Penerima selalu `attendees.email` pada tiket yang bersangkutan; alamat
  penyelenggara diambil dari `events.created_by` → `profiles.email`. `From`
  memakai alamat penyelenggara hanya bila diizinkan penyedia (sama dengan
  `SMTP_USER`/`EMAIL_FROM`, atau domainnya ada di
  `EMAIL_ORGANIZER_FROM_DOMAINS`); selain itu `From` = `EMAIL_FROM` terverifikasi
  dan penyelenggara menjadi `Reply-To`. Tidak ada kredensial email pribadi
  penyelenggara yang disimpan.
- Lampiran PDF memakai desain & orientasi tiket. Retry memakai backoff
  (`EMAIL_RETRY_BASE_DELAY_MS` × nomor percobaan), dibatasi 5 percobaan
  otomatis, menghormati `next_attempt_at`, dan tersedia lewat worker periodik,
  `POST /api/admin/email/retry`, `POST /api/tickets/:id/email`, dan
  `npm run retry:emails` — tanpa membuat tiket/transaksi baru.
- Tombol kirim ulang memakai jalur eksplisit (`force`): mengirim ulang tiket
  yang sama (nomor tiket & PDF tidak berubah) dengan cooldown
  `EMAIL_RESEND_COOLDOWN_SECONDS`; kegagalan kirim ulang tidak menurunkan status
  `SENT` yang sudah ada. `DELIVERED` tidak pernah diklaim karena tidak ada bukti
  inbox.

**Backend (perbaikan integrasi)**

- `checkInController.assertScanPermission` tidak lagi memilih
  `event_members.status` (kolom tidak ada) — sebelumnya seluruh scan/check-in
  gagal 500.
- Query daftar peserta/export CSV tidak lagi memakai `profiles.phone` serta
  meng-cast `event_orders.status::text` agar `UNION` enum/text valid.
- `verifyTicketValidator` menerima `token` (scanner kamera) maupun `ticket_code`
  (input manual); sebelumnya hanya `ticket_code` sehingga semua scan ditolak 400.
- `updateAccountStatus` menerima `is_active` (dipakai layar Admin), `disabled`,
  dan `status`; respons akun menyertakan `is_active`.
- `moderateEvent` memetakan keputusan `PUBLISHED` ke `APPROVED` agar Admin dapat
  memulihkan event yang ditangguhkan melalui fungsi DB `moderate_event`.

**Alur per role (ringkas)**

| Role | Alur |
|---|---|
| Organizer | register/login → event → kategori tiket → publish otomatis → tautan publik/QR → peserta → export CSV → order per event → revenue → staff/membership |
| Guest | `/e/:eventId` → daftar (field dinamis) → konfirmasi nama+email → order 1 tiket → bayar simulasi/gratis → pemberitahuan berhasil + status email → kembali ke `/e/:eventId` (tiket hanya lewat email) |
| Staff | undang oleh Organizer (nama) → kode akses unik → buka tautan undangan → masukkan kode akses → scanner event itu → check-in → riwayat |
| Admin | login hasil provisioning → akun/suspend + audit → settings + history → overview/revenue/paket/langganan → moderasi event |

**QR, check-in, dan token**

QR memuat token opaque hasil HMAC (`ticketTokenService`); database hanya
menyimpan `token_hash`. Validasi dan check-in bersifat server-authoritative:
`VALID`, `ALREADY_USED`, `WRONG_EVENT`, `PAYMENT_REQUIRED`, `CANCELLED`,
`REVOKED`. Check-in menulis satu baris `check_ins` + `scan_logs` dalam satu
transaksi; percobaan kedua tidak menambah baris.

**E-tiket PDF**

Satu renderer (`ticketDesignService.buildTicketPdf` → `ticketPdfRenderer`) melayani
unduhan manual (`GET /api/tickets/:id/pdf`) dan lampiran email
(`emailService.buildPdfAttachment`), untuk event gratis maupun berbayar. Kanvas
tetap per orientasi (`landscape` 842 × 594 pt, `portrait` 440 × 704 pt) sehingga
satu sistem koordinat dipakai editor, pratinjau, template, dan PDF.

Sumber kebenaran geometri adalah `ticketDesignLayout`:

- setiap elemen (`title`, `ticket_id`, `instruction`, `qr`) disimpan sebagai
  fraksi kanvas 0..1 + ukuran huruf **pt kanvas** di `ticket_design.layout`;
- `resolveLayout()` menghitung bounding box tiap elemen (pembungkusan teks,
  penurunan ukuran huruf proporsional, dan pemotongan elipsis sebagai upaya
  terakhir) sehingga editor dan renderer memakai perhitungan yang sama;
- `findOverlaps()`/`validateLayout()` mendeteksi elemen bertumpuk dan elemen di
  luar kanvas; endpoint simpan **menolak** konfigurasi yang bertabrakan sehingga
  PDF tidak pernah memuat tulisan yang tertutup QR Code.

Nilai default (diukur dari `docs/references/desain_tiket_referensi.png`):
judul `E-TIKET [NAMA ACARA]` Times New Roman Bold 50 pt di kiri 4,45%/atas
2,86%; `ID TIKET: ...` 30 pt regular di atas 14,70%; instruksi penukaran 30 pt
regular di atas 21,65%; QR Code x 5,95%, y 32,60%, sisi 42,31% tinggi kanvas;
pembagian panel pink/krem 55,8% lebar kanvas. Hanya tiga teks dinamis itu yang
dicetak (nama peserta, kategori, jadwal, dan lokasi tidak dicetak) agar tata
letak sesuai referensi.

Font ditangani `ticketFontService`: berkas TTF Times New Roman (env
`TICKET_FONT_REGULAR`/`TICKET_FONT_BOLD`, aset `backend/assets/fonts/`, atau font
sistem) didaftarkan ke PDFKit sehingga **tertanam** di PDF; bila tidak tersedia,
dipakai base-14 `Times-Roman`/`Times-Bold` yang metriknya identik agar tata letak
tidak bergeser. Berkas TTF tidak di-commit karena berlisensi Microsoft.

Posisi & ukuran elemen diatur Organizer lewat
`PUT /api/events/:id/ticket-design` dengan `layout_only: true` (tanpa unggah
ulang berkas; juga berlaku saat belum ada berkas desain). Desain dipilih dengan
urutan kategori → event → default sistem; kandidat yang filenya hilang dilewati
agar desain unggahan tidak tergantikan desain default. Desain kustom digambar
`contain` sehingga rasio asli terjaga. ID publik tiket `ETK-XXXXXX` disimpan pada
`tickets.ticket_code` (kolom unik yang sudah ada) sementara `tickets.id` tetap
primary key, sehingga tidak ada perubahan schema; kode lama `TKT-<uuid>` tetap
dapat divalidasi lewat `tickets.qr_code_data`. Nama lampiran/unduhan mengikuti
`E-TIKET Nama Peserta.pdf` dari `attendees.name`.

Editor Flutter (`TicketDesignPanel` + `TicketCanvasPreview`) memakai cermin
perhitungan yang sama (`apps/lib/models/ticket_layout_model.dart`): pratinjau
menggambar teks pada ukuran pt, QR pada kotak hasil `resolve()`, bounding box
setiap elemen, penanda merah untuk elemen bertabrakan, slider posisi, input
angka untuk ukuran huruf (pt), dan tombol reset ke default. Validasi klien dan server identik, sehingga konfigurasi
yang terlihat benar di editor juga benar di PDF.

**Undangan staf berbasis nama + kode akses**

- Organizer hanya memasukkan **nama staf**. Backend (`staffInvitationController`)
  membuat kode akses 8 karakter dari alfabet tanpa karakter ambigu
  (`0/O/1/I/L`), lalu menyimpannya sebagai:
  - `event_invitations.access_code_hash` — SHA-256 untuk verifikasi
    constant-time, dengan **indeks unik global** sehingga dua staf (pada event
    yang sama maupun berbeda) tidak mungkin berbagi kode;
  - `event_invitations.access_code_cipher` — ciphertext AES-256-GCM
    (`STAFF_ACCESS_SECRET`) agar Organizer dapat menampilkan kembali kode milik
    event-nya tanpa menyimpan plaintext.
- `event_invitations.staff_name` menyimpan nama staf; `email` menjadi nullable
  karena staf tidak wajib punya akun. Undangan lama (email-based) tetap valid,
  dan dapat dimigrasikan dengan menekan "Buat Kode Baru" (regenerate).
- **Alur UI Organizer (tab Ringkasan detail event).** Bagian *Staf Panitia*
  (`OrganizerStaffSection`) memuat **satu tautan akses staf untuk seluruh staf
  event** yang ditampilkan langsung (bukan di menu titik tiga) beserta tombol
  salin, lalu daftar staf + kode akses masing-masing. Bila belum ada staf, hanya
  tombol **Tambah Staf** serta **Unduh CSV** yang tampil. Dialog tambah staf
  hanya meminta **nama** — Organizer tidak mengatur izin staf karena staf hanya
  melakukan registrasi/pemindaian; izin bawaan ditetapkan backend
  (`VIEW_EVENT`, `SCAN_TICKET`, `CHECK_IN_TICKET`). Setelah berhasil, kode akses
  langsung muncul pada daftar. Halaman `TeamManagementScreen` menampilkan tautan
  yang sama sebagai banner agar tidak ada lagi tautan berbeda per staf.
- **Mode demo (`MOCK_MODE=true`).** `StaffInvitationService` dan
  `StaffAccessService` memakai `DemoStaffInvitationStore` (in-memory) seperti
  layanan lain di proyek, sehingga tombol *Tambah Staf* tidak lagi gagal
  jaringan saat aplikasi didemokan tanpa backend: undangan yang dibuat tetap
  ada pada pemuatan daftar berikutnya, dan kode aksesnya dapat dipakai pada
  halaman `/staff-access/event/{eventId}`. Aturan penolakan demo mengikuti
  backend (404 event/undangan tidak dikenal, 401 kode salah atau kode milik
  event lain, 403 dicabut, 409 belum punya kode, 410 kedaluwarsa). Mode API
  tetap default dan tetap menjadi satu-satunya jalur otorisasi nyata.
- **Tautan akses yang dapat dibuka.** `invite_url` dari backend dibangun dari
  `APP_PUBLIC_URL` server; karena backend hanya melayani `/storage` (bukan
  halaman Flutter), nilai itu sering menunjuk host API. Klien karena itu
  meresolusikan tautan lewat `AppConfig.publicStaffEventAccessUrl` — origin
  aplikasi yang sedang berjalan diutamakan, tautan server hanya fallback (pola
  yang sama dengan `publicRegistrationUrl`). Pada mode demo dipakai
  `AppConfig.demoAppOrigin`.
- **Prasyarat database (sudah terpenuhi).** Fitur ini membutuhkan migration
  `20261201000000_staff_access_codes`, yang sudah diterapkan ke database
  (lihat `docs/DATABASE.md`). Backend tetap memeriksa kesiapan skema di awal
  request (`assertStaffSchemaReady`); bila kolom belum ada (mis. database lain
  yang belum dimigrasikan), backend membalas **424** dengan pesan yang dapat
  ditindaklanjuti dan bagian *Staf Panitia* menampilkannya sebagai banner
  kegagalan (bukan "belum ada staf").
- **CORS wajib mengizinkan `X-Staff-Session`.** Header sesi staf adalah header
  kustom, sehingga browser mengirim preflight `OPTIONS` lebih dulu. Tanpa entri
  tersebut pada `allowedHeaders` (`backend/src/app.js`), SEMUA request staf pada
  Flutter Web diblokir (pemulihan sesi, validasi tiket, check-in, logout) —
  gejalanya halaman scanner menampilkan "Periksa ulang sesi" walaupun kode akses
  benar. `Content-Disposition` dan `X-Registration-Count` juga diekspos untuk
  unduhan CSV.
- **Kredensial staf tidak boleh tertimpa sesi akun.** `ApiClient` memilih
  kredensial per jalur: endpoint `/staff-access/**` dan `/staff-invitations/**`
  selalu memakai `X-Staff-Session` (dan **tidak** mengirim `Authorization`),
  sedangkan endpoint lain memakai JWT akun. Sebelumnya `Authorization` dikirim
  lebih dulu ketika Organizer juga login di browser yang sama, sehingga
  `/staff-access/session` dianggap bukan request staf dan dibalas 401 —
  gejalanya scanner menampilkan "Tidak memiliki akses ke scanner" tepat setelah
  kode akses yang benar diterima. Pemulihan sesi juga hanya menghapus sesi pada
  penolakan 401/403, bukan pada gangguan jaringan.
- **Ekspor CSV daftar staf** (`staff_invitation_csv.dart`) memakai kolom
  `No, Nama, Kode Akses`, mengutip nilai berkoma, mengamankan formula injection,
  dan mengawali berkas dengan BOM agar rapi di Excel. Hanya staf dengan kode
  aktif yang diekspor (bukan yang dicabut/kedaluwarsa). Unduhan berkas nyata
  tersedia di Flutter Web (`staff_csv_download_web.dart` via `package:web`);
  platform lain menampilkan aksi salin CSV karena belum ada penulis berkas tanpa
  plugin tambahan.
- `POST /api/staff-access/validate` adalah satu-satunya pintu masuk scanner.
  Dua bentuk permintaan diterima:
  - `{ event_id, access_code }` — tautan akses **per event** (mekanisme aktif).
    Undangan dicari dengan `WHERE event_id = $1 AND access_code_hash = $2`,
    sehingga kode milik event lain tidak pernah cocok; kode yang tidak terdaftar
    pada event itu dibalas **401** tanpa menyebut event lain.
  - `{ invitation_id, access_code }` — tautan lama per undangan.
  Setelah kode terbukti cocok, backend memeriksa status undangan
  (`PENDING`/`ACCEPTED`, bukan `REVOKED`), masa berlaku, lalu menerbitkan JWT
  sesi staf (`typ: staff_access`, `sid`, `event_id`) dengan masa berlaku
  `STAFF_SESSION_TTL`. `GET /api/staff-access/event/:eventId` menyediakan
  pratinjau publik event (tanpa nama staf/kode) untuk halaman autentikasi.
- `staffAuthMiddleware` memverifikasi token dan **memuat ulang undangan** pada
  setiap request, sehingga pencabutan/kedaluwarsa langsung berlaku. Token dikirim
  lewat header `X-Staff-Session` (dipisah dari `Authorization` akun) dan dapat
  dicabut melalui `revoked_tokens` saat logout.
- `assertScanPermission`/`assertMemberPermission` menerima sesi staf hanya bila
  `event_id` token sama dengan event yang diakses (tidak ada akses lintas event)
  dan undangan memiliki permission yang diminta (`SCAN_TICKET`,
  `CHECK_IN_TICKET`, dst.). Endpoint `/api/tickets/validate`, `/api/tickets/verify`,
  `/api/check-ins*`, dan daftar peserta memakai `staffOrUserAuth` sehingga JWT
  Organizer/Admin tetap berjalan seperti sebelumnya.
- Check-in oleh staf tanpa akun dicatat pada `check_ins.staff_invitation_id`
  (kolom baru) sementara `actor_user_id` boleh `NULL`; riwayat menampilkan nama
  staf dari undangan.

**Keputusan produk yang ditegakkan**

- C-01: biaya admin order ditentukan otomatis oleh sistem sebesar 10% dari subtotal tiket berbayar (Rp 0 untuk tiket gratis); konfigurasi komisi tiket dan biaya layanan tetap dihapus dari Pengaturan Admin.
- C-02: publikasi event otomatis saat valid; tidak ada approval manual Admin.
- C-03: katalog paket menyimpan harga, jenis paket (`billing_mode`), durasi fleksibel, kuota event, benefit, dan batas tiket dari Admin. Jenis `DURATION` membatasi masa aktif (`ends_at` dihitung dari `duration_value`/`duration_unit`), sedangkan `EVENT_QUOTA` membatasi jumlah event yang dapat dibuat dan tidak memakai masa aktif (`ends_at` hanya horizon jauh). Kuota dicatat pada `subscriptions.events_used` di dalam transaksi `POST /api/events` dengan lock baris langganan, sehingga retry/request bersamaan tidak melewati batas. Limit gratis 100 tiket per event dan 100 event tetap diberlakukan backend pada konfigurasi kategori, order, dan pembuatan event. Pembelian berbayar Organizer tetap memakai simulasi Virtual Account melalui `GET /api/subscriptions/payments/:id` dan `POST /api/subscriptions/payments/simulate`; perubahan konfigurasi tidak menulis ulang periode langganan aktif. Mutasi administratif (tangguhkan, aktifkan kembali, perpanjang) tetap melalui API dengan audit log. Paywall/entitlement Organizer di luar batas tiket per event dan kuota event masih terbuka.

**Ketahanan schema (penting saat deploy).** Kolom jenis paket berasal dari migration `20261204000100_plan_billing_modes`. Backend mendeteksi keberadaannya lewat `src/services/schemaCapabilities.js` dan memilih query yang aman, sehingga urutan deploy backend-lalu-migration tidak menyebabkan error `42703`/HTTP 500 pada pembuatan event, aktivasi paket, simulasi pembayaran, maupun daftar langganan Admin. Konsekuensinya, selama migration belum diterapkan kuota event paket berbayar tidak ditegakkan (perilaku lama) dan pembuatan paket `EVENT_QUOTA` ditolak `409` dengan pesan yang menyebut migration. Setelah migration diterapkan, fitur kuota aktif otomatis tanpa perubahan kode. Kode error schema drift (`42703`/`42P01`) dipetakan middleware menjadi `503` dengan pesan yang dapat ditindaklanjuti, bukan `500` generik.


## Alur kerja

Alur kerja kanonik ada di [`AGENTS.md`](../AGENTS.md) (kelas tugas §1, protokol
otonom §2, verifikasi bertingkat §7). Ringkasnya:

1. Tentukan kelas tugas (S/M/L) lalu baca hanya konteks yang diperlukan; jangan
   membaca seluruh PRD/arsitektur untuk perubahan kecil.
2. Hindari perubahan bisnis, database dan dependency saat tugas hanya tooling.
   Developer 1–3 tidak mengubah atau menjalankan perubahan DB; proposal diserahkan
   kepada FINISHING. Folder `task/` bersifat arsip dan tidak dibaca default.
3. Gunakan fixtures sintetis; jangan mengarahkan pengujian ke data produksi.
4. Verifikasi targeted saat iterasi: `flutter analyze <path>` (dari `apps/`) atau
   `node scripts/check-syntax.js <path>` (dari `backend/`).
5. Sebelum PR, jalankan suite penuh: `flutter pub get` + `flutter analyze
   --no-fatal-infos` (dari `apps/`), `npm run check` + `npm run format:check` +
   `npm run validate:skills` (dari `backend/`).
6. Tinjau diff ter-scope, periksa secret dan dokumentasi, catat hasil/batasan.


Git hook `.githooks/pre-push` dapat diaktifkan per clone dengan
`git config core.hooksPath .githooks`. Hook menjalankan seluruh pemeriksaan kode
sebelum push dan memerlukan dependency lokal yang telah disiapkan. GitHub Actions
menjalankan quality workflow pada semua push dan pull request; maintainer harus
menjadikan status `PR Quality Gate` required melalui branch protection/ruleset
agar kegagalan memblokir merge. Konflik sinkronisasi branch dilaporkan dengan
daftar file dan instruksi resolusi pada ringkasan job.

`npm run format:check` memeriksa trailing whitespace dan JSON, bukan formatter
penuh. `npm run validate:skills` memeriksa frontmatter, nama skill unik, dan target
link relatif pada katalog, seluruh skill, serta `AGENTS.md`, `README.md`,
`CONTRIBUTING.md`, dan `PR_QUALITY_GATE.md`. `check-syntax.js` dan
`check-format.js` menerima argumen path untuk pemeriksaan targeted; tanpa argumen
keduanya memeriksa seluruh `backend/` seperti di CI.
ESLint/Prettier belum dipasang: instalasi dicoba tetapi registry npm tidak
tersedia pada sesi audit.

## UI quality

Gunakan design tokens/theme dan widgets proyek sebelum menambah komponen baru.
Periksa Android/web layout sempit dan lebar, teks panjang, fokus/keyboard,
semantics/label, kontras, serta loading/error/empty/success state. Belum ada
visual regression runner atau audit accessibility otomatis yang dikonfigurasi.

### Tema Light/Dark (mode tampilan)

- Sumber token warna tunggal: `apps/lib/core/theme/app_palette.dart`
  (`AppPalette.light` dan `AppPalette.dark`). Token dipisah menurut fungsi
  (`background`, `canvas`, `surface`, `surfaceElevated`, `surfaceMuted`, `border`,
  `textPrimary/Secondary/Muted`, `onBrand`, `brandInk`, `scrim`, `primary`,
  `primaryEmphasis`, `primarySoft`, `accentSoft`, status `error/success/warning`
  beserta latar lembutnya, `glow`, dan `qrSurface/qrInk`).
- `AppTheme` membangun satu `ThemeData` dari palet aktif (`AppTheme.theme`) dan
  menyediakan alias token lama (`pureWhite`, `offBlack`, `surfaceColor`,
  `subtleGray`, `slateGray`, `ashGray`, `warmLightGray`, `softTerracottaBg`,
  `warmCanvas`, ...) sebagai getter, sehingga seluruh halaman ikut tema tanpa
  penulisan ulang. Light Mode memakai nilai identik dengan desain sebelumnya.
- `ThemeProvider` (`core/theme/theme_provider.dart`) menyimpan mode
  (`light`/`dark`/`system`), menetapkan palet aktif, mengikuti brightness
  perangkat pada mode `system`, dan memaksa elemen yang sedang aktif membangun
  ulang (`rebuildAllElements`) agar pergantian tema berlaku seketika tanpa reload
  dan tanpa kehilangan state navigasi/form.
- Preferensi disimpan oleh `ThemePreferenceStore` (`flutter_secure_storage`,
  kunci `theme_mode`, cadangan memori bila penyimpanan tidak tersedia) dan
  dibaca di `main.dart` sebelum `runApp` untuk menghindari flash warna. Default
  Light Mode bila pengguna belum pernah memilih.
- Kontrol ada di `ThemeModeToggle` (`core/widgets/theme_mode_toggle.dart`, ikon
  matahari/bulan/sistem) dan dipasang pada Drawer peserta, Profil Organizer, dan
  Profil Admin.
- Permukaan kode QR memakai `qrSurface`/`qrInk` (putih di atas hitam) agar tetap
  terbaca pemindai pada kedua mode; pratinjau desain tiket
  (`ticket_canvas_preview.dart`) sengaja mempertahankan warna karya tiket.
- Validasi: `apps/test/core/theme/theme_mode_test.dart` (nilai palet, brightness
  tema, pembangunan ulang halaman aktif, penyimpanan preferensi).

### Skeleton loading dan shimmer

State loading halaman memakai kerangka konten (*skeleton*) beranimasi shimmer,
bukan spinner berputar. Tujuannya: pengguna melihat struktur halaman yang akan
muncul, sehingga tidak ada lompatan tata letak saat data tiba.

- Sumber komponen tunggal: `apps/lib/core/widgets/skeleton/`
  (`skeleton.dart` sebagai satu-satunya file yang perlu diimpor).
  - `app_shimmer.dart` — `AppShimmer`, satu `AnimationController` + satu
    `ShaderMask` untuk satu kelompok skeleton. Semua blok di dalamnya berkilau
    seirama, sehingga biaya animasi tetap satu ticker per kelompok (bukan per
    baris). `TickerProviderStateMixin` mematikan ticker saat subtree tidak
    terlihat, dan animasi berhenti bila `MediaQuery.disableAnimations` atau
    `MediaQuery.accessibleNavigation` aktif (*reduced motion*).
  - `skeleton_box.dart` — primitif `SkeletonBox`, `SkeletonLine`,
    `SkeletonCircle`, `SkeletonPill`, `SkeletonText`, `SkeletonCard`, dan
    `SkeletonBlock` (pembungkus kelompok: menyalakan shimmer + menandai area
    sebagai *live region* bagi pembaca layar), beserta token dimensi
    `SkeletonSizes` yang mengikuti `cardTheme` aplikasi.
  - `skeleton_composites.dart` — kerangka yang meniru komponen asli
    (`SkeletonEventCard`, `SkeletonOrderCard`, `SkeletonTicketCard`,
    `SkeletonNotificationTile`, `SkeletonListCard`/`SkeletonListTile`,
    `SkeletonStatCard`/`SkeletonStatGrid`, `SkeletonChartCard`,
    `SkeletonField`, `SkeletonInfoRow`, `SkeletonSectionHeader`).
  - `skeleton_pages.dart` — `SkeletonListLayout` untuk daftar berpading seragam.
- Warna memakai token palet, bukan warna baru: `AppPalette.skeletonBase`
  (= `surfaceMuted`) dan `AppPalette.skeletonHighlight` (kilau yang dihitung dari
  `surfaceMuted`, lebih redup pada Mode Gelap). Karena itu Light Mode dan Dark
  Mode otomatis memakai kontras yang sesuai.
- Pola pemakaian pada layar: skeleton hanya dirender pada cabang state
  `isLoading` (mis. `if (provider.isLoading) return const _XxxSkeleton();`),
  sedangkan state error/empty/success tetap memakai komponen yang sudah ada.
  `AdminLoadingView` dan `OrganizerLoadingView` kini memakai skeleton dan tetap
  menampilkan label "sedang dimuat" sebagai teks nyata agar terbaca pembaca
  layar.
- Spinner yang **sengaja dipertahankan** adalah indikator aksi singkat di dalam
  tombol/overlay (`_isSaving`, `_isSubmitting`, `_isDownloading`,
  `_isProcessing`, unduh CSV, banner sinkronisasi), karena bukan placeholder
  konten halaman.
- Validasi: `apps/test/core/widgets/skeleton_test.dart` (placeholder tampil tanpa
  `CircularProgressIndicator`, label live region, animasi berhenti saat reduced
  motion, token warna Light/Dark).

### Skeleton halaman login (akurasi piksel)

Skeleton login **bukan** tata letak skeleton tersendiri: ia adalah halaman login
yang sama yang dirender tanpa isi visual.

- `AuthShell` (`features/auth/widgets/auth_shell.dart`) punya dua konstruktor
  yang berbagi satu pohon widget: `AuthShell(...)` untuk halaman nyata dan
  `AuthShell.skeleton(...)` untuk state memuat. Keduanya memakai `LayoutBuilder`,
  `AuthVisuals.layoutFor`, `_AuthHeader`, `_AuthFormArea`, dan `_AuthFormBody`
  yang sama, sehingga tinggi header, gelombang, gutter, `bodyTopPadding`, batas
  lebar kolom, padding scroll, dan jarak antar elemen berasal dari kode yang
  identik. Yang berbeda hanya isi: `title`/`description`/`subtitle` menjadi
  `Widget` sehingga state nyata mengirim `Text` dan state skeleton mengirim blok
  placeholder (gaya tipografi dihitung sekali di `AuthShell.build` lalu dipakai
  kedua state).
- Placeholder (`features/auth/widgets/auth_skeleton.dart`):
  - `AuthTextSkeleton` mengukur teks nyata dengan `TextPainter` — gayanya
    **digabung dengan `DefaultTextStyle`** (`AuthTextMetrics.resolveStyle`)
    persis seperti `Text` — lalu membuat satu batang per baris dengan tinggi dan
    lebar baris hasil pengukuran. Tinggi totalnya sama dengan tinggi `Text`
    aslinya, termasuk saat teks membungkus menjadi 2–3 baris di layar sempit.
  - `AuthGhostBox` memakai *ghost layout*: komponen asli dirender transparan
    untuk menentukan ukuran kotak, lalu ditimpa satu batang. Dipakai untuk
    wordmark, tautan `Lupa Password?`, dan footer, karena ukurannya ditentukan
    tipografi internal `TextButton` dan `Wrap` (termasuk perpindahan baris).
  - `AuthFieldSkeleton` memakai `InputDecorator` dengan `contentPadding` 18/17,
    radius `AuthVisuals.fieldRadius`, dan lebar border 1.4 yang sama seperti
    `AuthTextField`. Tinggi isian asli hanya ditentukan tinggi baris teks (ikon
    prefix tidak menambah tinggi), sehingga baris skeleton dikunci ke tinggi
    teks tersebut.
  - `AuthButtonSkeleton` memakai `AuthVisuals.primaryButtonHeight` (54) dan
    radius pill; `AuthIllustrationSkeleton` memakai `metrics.illustrationSize`
    yang sama dengan `TicketIllustration`.
  - Batang di atas gradasi gelap header memakai `AuthSkeletonTones.onBrandBar`
    (putih transparan) agar tetap terbaca di Mode Terang maupun Mode Gelap.
- Dipasang sebagai `_LoadingScreen` di `app.dart` (fase pemulihan sesi). Karena
  `LoginScreen` memakai kerangka yang sama, transisi skeleton → login tidak
  menggeser satu komponen pun.
- Validasi:
  - `apps/test/features/auth/login_skeleton_geometry_test.dart` membandingkan
    tujuh anchor (`auth-header`, `auth-form-scroll`, `auth-form-content`, kedua
    isian, tautan, tombol) antara skeleton dan halaman login pada 320×640,
    390×844, 768×1024, dan 1440×900 dengan toleransi 0,05 px; ditambah penjaga
    regresi yang memastikan geometri halaman login **asli** tidak berubah dari
    nilai terukur sebelum skeleton ditambahkan.
  - `apps/test/features/auth/login_skeleton_screenshot_test.dart` menulis PNG
    `login_skeleton_{light,dark}.png` dan `login_loaded_{light,dark}.png` ke
    `apps/build/screenshots/` untuk pemeriksaan visual berdampingan.
  - Batas validasi: tangkapan layar berasal dari widget test (font uji Flutter,
    bukan Roboto perangkat), jadi yang terverifikasi adalah tata letak dan
    komposisi, bukan bentuk glyph; belum ada tangkapan dari perangkat/browser
    sungguhan.

## Batas integrasi dan keamanan

Supabase, kamera scanner, payment, autentikasi provider, API end-to-end dan
deployment memerlukan konfigurasi/layanan yang tidak disediakan untuk pengujian lokal.
Jangan mengekspos `SUPABASE_SERVICE_ROLE_KEY` atau `JWT_SECRET` ke Flutter.
Otorisasi harus ditegakkan di server; role UI bukan boundary keamanan.
