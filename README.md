# E-Ticket Event & QR Scanner

## Panduan developer dan AI

- Instruksi AI dan aturan wajib: [`AGENTS.md`](AGENTS.md) — termasuk kelas tugas
  (S/M/L), anggaran konteks, verifikasi bertingkat, dan batas perubahan.
  Perintah seperti "Kerjakan Developer N Tahap M" adalah otorisasi implementasi;
  AI bekerja autonomous sampai selesai tanpa approval tambahan. Developer 1
  Tahap 1 dikecualikan dan berstatus FROZEN.
- Folder `task/` adalah arsip historis dan **tidak** dibaca AI secara default;
  aturan yang masih berlaku sudah ada di `AGENTS.md`.
- Satu-satunya PRD aktif: [`PRD.md`](PRD.md). OPEN DECISION tidak menghentikan
  pekerjaan: AI memilih interpretasi paling aman dan konsisten PRD, lalu
  mencatatnya sebagai asumsi pada laporan.
- Katalog skill: [`SKILL.md`](SKILL.md). Arsitektur: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).
  Database: [`docs/DATABASE.md`](docs/DATABASE.md). Sistem kerja AI dan hasil
  pengukurannya: [`docs/AI_WORKFLOW.md`](docs/AI_WORKFLOW.md).
- Kontribusi, hook pre-push, dan PR Quality Gate: [`CONTRIBUTING.md`](CONTRIBUTING.md)
  dan [`PR_QUALITY_GATE.md`](PR_QUALITY_GATE.md). CI menjalankan pemeriksaan
  backend dan Flutter pada setiap push/PR lalu menerbitkan status `PR Quality Gate`.

Versi tool yang dipakai CI: Node.js 22 dan Flutter 3.47.9 stable.

Pemeriksaan cepat (targeted, cukup untuk iterasi):

```bash
cd backend
node scripts/check-syntax.js src/controllers/authController.js   # file yang berubah
node scripts/check-format.js src/controllers/authController.js   # bila format/JSON berubah
```

Pemeriksaan penuh (sebelum PR, sama dengan CI):

```bash
cd backend
npm run check
npm run format:check

cd apps
flutter pub get
flutter analyze --no-fatal-infos

# dari root repository
npm --prefix backend run validate:skills
```

`flutter analyze` lokal saat ini mengeluarkan temuan info yang sudah ada di
kode; CI memakai `--no-fatal-infos` tetapi tetap gagal untuk error/warning.
`npm run format:check` memeriksa trailing whitespace dan validitas JSON —
belum setara dengan formatter penuh. Detail tambahan ada di
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) bagian “Alur kerja”.


## Mode aplikasi

Aplikasi memakai API backend secara default. Tanpa `--dart-define`, alamat
backend mengikuti target yang dijalankan: web/desktop memakai
`http://127.0.0.1:5000/api`, emulator Android memakai
`http://10.0.2.2:5000/api`. Untuk perangkat fisik atau host lain, atur
`API_BASE_URL` eksplisit saat build:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api
```

Mode demo hanya aktif jika diminta eksplisit dengan
`--dart-define=MOCK_MODE=true`. Persona demo pada mode itu tidak memakai akun
database dan bukan jalur login Admin. Akun Admin sebenarnya dibuat di tabel
`profiles` dengan `npm run admin:provision` setelah `ADMIN_EMAIL`/`ADMIN_PASSWORD`
diisi pada `backend/.env` (lihat `backend/README.md`).

Login Admin pada mode API memakai nilai `ADMIN_EMAIL` (atau `ADMIN_USERNAME`)
dan `ADMIN_PASSWORD` dari `backend/.env`. Alamat `admin@event.com` hanya persona
demo dan **tidak** ada di database. Sebelum mencoba masuk, pastikan backend
berjalan; bila koneksi gagal, layar login menampilkan pesan error dari backend
apa adanya (halaman autentikasi tidak lagi memuat tombol diagnostik
**Cek koneksi server**).

### Fitur autentikasi yang belum tersedia

- **Lupa Password**: backend belum memiliki endpoint pemulihan kata sandi.
  Tautan `Lupa Password?` membuka halaman `/forgot-password` yang menjelaskan
  keterbatasan ini beserta langkah manual yang dapat ditempuh; tidak ada
  formulir reset semu.
- **Google Sign-In**: belum ada paket `google_sign_in` maupun endpoint
  verifikasi token Google di backend. Pemisah `atau lanjut dengan` dan tombol
  Google hanya dirender bila `AuthCapabilities.googleSignIn` di
  `apps/lib/features/auth/widgets/auth_visuals.dart` diaktifkan bersama handler
  autentikasi yang nyata.
- **Tetap masuk**: didukung. Bila tidak dicentang, token hanya disimpan di
  memori sehingga sesi berakhir saat aplikasi ditutup.

### Status integrasi (Tahap 3)

Pada mode API (default), seluruh alur PRD sudah memakai API + PostgreSQL:
auth/role, event & kategori tiket, auto-publish, form peserta dinamis, order
guest, pembayaran simulasi, tiket QR + check-in, undangan/membership staf,
peserta & export CSV, order per event, revenue Organizer, serta konsol Admin
(akun, audit, settings, overview, paket, langganan, transaksi, moderasi,
laporan).

Order memakai biaya admin sistem sebesar 10% dari subtotal untuk tiket berbayar
(Rp 0 untuk tiket gratis); hasil simulasi pembayaran hanya dapat diaktifkan
eksplisit di backend non-produksi melalui `SIMULATED_PAYMENTS_ENABLED=true`.

### Demo web

```bash
# dari root repository
cd apps
flutter build web --release --dart-define=API_BASE_URL=http://127.0.0.1:5000/api
cd ..
node scripts/serve-web.js 3100 apps/build/web
```

Buka `http://127.0.0.1:3100`. Isi `APP_PUBLIC_URL` dan `ALLOWED_ORIGINS` pada
`backend/.env` dengan origin tersebut agar tautan publik event dan CORS benar
(mis. `APP_PUBLIC_URL=http://localhost:3100`).

Alternatif tanpa build lokal: `cd apps; flutter run -d chrome --web-port=3100`
lalu sesuaikan `APP_PUBLIC_URL`/`ALLOWED_ORIGINS` ke port tersebut.
