# Validasi kebersihan dan pemulihan proyek setelah optimasi ukuran

Dokumen ini mencatat pemeriksaan akhir setelah optimasi ukuran folder (lihat
[`AUDIT_UKURAN_PROYEK.md`](AUDIT_UKURAN_PROYEK.md)). Tujuannya membuktikan proyek
masih **portabel dan dapat dipulihkan dari repository GitHub** tanpa bergantung
pada cache atau artefak lokal yang sudah dibersihkan.

**Tidak ada perubahan pada source code, schema/migration, API, UI/UX, maupun
fitur aplikasi.** Seluruh pengujian dijalankan pada clone terpisah di direktori
sementara; proyek utama hanya dibaca.

## 1. Ringkasan hasil

| Aspek | Status | Bukti |
|---|---|---|
| Clone ulang dari GitHub | **PASS** | `git clone` → 544 file terlacak, commit `4219f31` (branch `main`) |
| Dependency Node.js + lockfile | **PASS** | `npm ci` → 224 paket, 22 s, `package-lock.json` tidak berubah |
| Dependency Flutter + lockfile | **PASS** | `flutter pub get` → `Got dependencies!`, `pubspec.lock` tidak berubah |
| Prisma (schema + migration) | **PASS** | `prisma validate` → schema valid; 13 migration + `migration_lock.toml` lengkap |
| Dependency Python (alat manual) | **GAGAL sebagian** | `requirements.txt` tidak memuat `pypdfium2` dan `Pillow` (lihat F-1) |
| Artefak build/cache di repo | **PASS** | 0 file terlacak yang cocok `node_modules/`, `build/`, `.dart_tool/`, `.venv/`, `storage/` |
| `.gitignore` | **PASS** dengan catatan | Tidak ada source/aset/konfigurasi yang terabaikan (lihat F-3) |
| File penting setelah clone | **PASS** | Semua manifest, lockfile, schema, template tiket, dan workflow CI tersedia |
| Environment variable | **PASS** dengan catatan | Variabel wajib tercakup; beberapa variabel opsional belum ada di `.env.example` (F-2) |
| Pemulihan `backend/.venv` | **PASS** dengan catatan | Venv baru berhasil dibuat; perintah instalasi belum lengkap (F-1) |
| Mekanisme `backend/storage/` | **PASS** dengan catatan | Dibuat otomatis saat unggah; belum ada prosedur backup/restore (F-6) |
| Menjalankan backend dari clone | **PASS** | `node server.js` menyala; tanpa `.env` gagal dengan pesan jelas |
| Menjalankan Flutter dari clone | **PASS** | `flutter analyze` bersih; `flutter test` 150 test lulus |

Kesimpulan singkat: **repository dapat dipulihkan dan dijalankan dari nol**.
Satu masalah nyata ditemukan pada dependency alat validasi Python (bukan
dependency runtime), sisanya berupa ketidaklengkapan dokumentasi/konfigurasi
minor.

## 2. Metode pengujian

- Clone bersih dari remote GitHub (`https://github.com/azbyte/e_ticket_event_qr_scane.git`,
  `--depth 1`) ke direktori sementara `%TEMP%\eticket_recovery_check\repo`,
  sehingga tidak ada `node_modules`, `.dart_tool`, `build`, `.venv`, `.env`,
  maupun `storage/` warisan mesin pengembang.
- Semua instalasi dan pemeriksaan dijalankan **di dalam clone**, bukan di proyek
  utama. `.env` pada clone dibuat dari `.env.example` (nilai placeholder).
- Ukuran repo diukur dari sisi Git (`git ls-files`, `git count-objects -vH`),
  bukan dari working tree lokal.
- Verifikasi "di-ignore" memakai `git check-ignore -v`, bukan asumsi dari nama
  folder.

Ukuran yang harus diunduh tim: **pack Git 2,64 MiB**, payload file terlacak
**8,04 MB** (544 file). Sebelum optimasi, working tree ± 5,3 GB.

## 3. Hasil pemeriksaan konfigurasi dependency

### 3.1 Flutter (`apps/`)

| Item | Kondisi |
|---|---|
| `pubspec.yaml` | Terlacak; SDK `^3.13.2`; 10 dependency + `flutter_lints` |
| `pubspec.lock` | Terlacak dan **konsisten** — `flutter pub get` tidak mengubahnya |
| `analysis_options.yaml` | Terlacak |
| Aset | `pubspec.yaml` tidak mendeklarasikan aset; `apps/lib` tidak memuat `AssetImage`/`Image.asset`, jadi tidak ada aset yang hilang |
| Konfigurasi runtime | Bukan `.env`: memakai `--dart-define` di `apps/lib/core/config/app_config.dart` (`API_BASE_URL`, `MOCK_MODE`, `DEMO_PASSWORD`, `APP_PUBLIC_URL`) |
| Platform | Scaffolding `android/`, `ios/`, `web/`, `windows/`, `linux/`, `macos/` lengkap; `local.properties`/`key.properties` **tidak** di-commit (portabel) |

Tidak ada path absolut milik mesin pengembang pada file terlacak (dicek dengan
`git grep` untuk pola `C:\Users` dan `d:\Kelas`).

### 3.2 Node.js (`backend/`)

| Item | Kondisi |
|---|---|
| `package.json` | Terlacak; 16 dependency runtime + 2 devDependency (`nodemon`, `prisma`) |
| `package-lock.json` | Terlacak dan **konsisten** — `npm ci` berhasil tanpa penyesuaian |
| `nodemon.json` | Terlacak |
| Node.js | `v22.17.1` lokal, sama dengan CI (`node-version: 22`) |

`npm ci` juga menjalankan `postinstall` Prisma sehingga `node_modules/.prisma/client`
terbentuk otomatis — tidak perlu langkah manual tambahan untuk boot server.

### 3.3 Prisma

| Item | Kondisi |
|---|---|
| `prisma/schema.prisma` | Terlacak; `npx prisma validate` → **schema valid** |
| `prisma/migrations/` | 13 direktori migration + `migration_lock.toml`, seluruhnya terlacak |
| `prisma/legacy-migrations/` | Terlacak beserta `README.md`; **tidak** dijalankan otomatis |
| `@prisma/client` + `prisma` CLI | Tercatat di `package.json` dengan versi pin `6.19.0` |

Catatan urutan: `npm run prisma:validate` **gagal** bila `backend/.env` belum ada
(`DATABASE_URL` dibaca dari environment oleh blok `datasource`). Ini perilaku
normal, bukan cacat schema — setelah `.env` dibuat dari `.env.example`, validasi
lulus. Urutan di `backend/README.md` (install → `cp .env.example .env` →
`prisma validate`) sudah benar.

### 3.4 Python (`backend/tools/`)

| Item | Kondisi |
|---|---|
| `tools/requirements.txt` | Terlacak, berisi `PyMuPDF>=1.24,<3`, `opencv-python-headless>=4.10,<6`, `numpy>=1.26` |
| Resolusi di venv baru | **PASS** — `pip install --dry-run -r tools/requirements.txt` pada venv Python 3.14 baru berhasil |
| Kelengkapan import | **TIDAK LENGKAP** — tiga skrip mengimpor modul di luar requirements (F-1) |

## 4. Kelengkapan dependency dan lockfile

| Ekosistem | Manifest | Lockfile | Verifikasi ulang | Hasil |
|---|---|---|---|---|
| Flutter/Dart | `apps/pubspec.yaml` | `apps/pubspec.lock` | `flutter pub get` | **PASS**, lock tidak berubah |
| Node.js | `backend/package.json` | `backend/package-lock.json` | `npm ci` (224 paket, 22 s) | **PASS**, lock tidak berubah |
| Prisma | `backend/package.json` (pin 6.19.0) | `backend/package-lock.json` | `prisma validate` + `postinstall` | **PASS** |
| Python | `backend/tools/requirements.txt` | — (tidak ada lock) | `pip install --dry-run` di venv baru | **PASS resolusi**, isi belum lengkap (F-1) |

Python tidak memiliki lockfile. Ini dapat diterima karena alat ini bukan
dependency runtime, tetapi rentang versi longgar (`>=`) membuat hasil render
tidak deterministik antar waktu. Dicatat sebagai rekomendasi, bukan blocker.

## 5. Folder hasil build dan cache

`git ls-files` tidak memuat satu pun file yang cocok dengan
`node_modules/`, `/build/`, `.dart_tool/`, `.venv/`, atau `storage/`
(**0 file**). Artinya pembersihan sebelumnya tidak menyisakan artefak yang
terlanjur di-commit, dan tidak diperlukan `git rm --cached`.

Seluruh item yang dihapus memang dapat dibuat ulang:

| Item | Dibuat ulang oleh |
|---|---|
| `apps/build/`, `apps/.dart_tool/` | `flutter pub get`, `flutter build`, `flutter test` |
| `apps/android/.gradle/`, `apps/android/.kotlin/` | build Android berikutnya |
| `backend/node_modules/.cache/` | perintah Prisma berikutnya |
| `backend/_verify-out/` | `npm run render:ticket-samples` |

Terbukti pada clone: `flutter pub get` + `flutter analyze` + `flutter test`
membangun ulang `.dart_tool/` dan `build/` dari nol tanpa error.

## 6. Audit `.gitignore`

Pola yang diverifikasi dengan `git check-ignore -v`:

| Path | Di-ignore oleh | Tepat? |
|---|---|---|
| `backend/.env` | `backend/.gitignore:9` | Ya (secret) |
| `backend/node_modules` | `backend/.gitignore:2` | Ya |
| `backend/.venv` | `.gitignore:68` | Ya |
| `backend/storage/` | `.gitignore:53` | Ya (data runtime) |
| `apps/build` | `apps/.gitignore:33` | Ya |
| `apps/.dart_tool` | `apps/.gitignore:29` | Ya |
| `.vscode/settings.json` | `.gitignore:12` | Ya (konfigurasi lokal) |

File penting **tidak** terabaikan: `*.dart`, `*.js`, `*.md`, `*.json`, `*.yaml`,
`pubspec.*`, `package*.json`, `schema.prisma`, `migrations/`, `requirements.txt`,
`pyrightconfig.json`, `backend/assets/ticket-templates/*.png`, dan
`backend/.env.example` (negasi `!.env.example` bekerja — file ini terlacak).

Catatan F-3: perbaikan `.gitignore` untuk cache Gradle/Kotlin
(`apps/android/.gradle/`, `apps/android/.kotlin/`, `.kotlin/`) **masih berupa
perubahan lokal yang belum di-commit**, sehingga clone dari GitHub belum
memilikinya.

## 7. Kelengkapan file penting setelah clone

Diverifikasi ada di clone: `apps/pubspec.yaml`, `apps/pubspec.lock`,
`apps/analysis_options.yaml`, `backend/package.json`,
`backend/package-lock.json`, `backend/.env.example`, `backend/server.js`,
`backend/prisma/schema.prisma`, `backend/prisma/migrations/migration_lock.toml`,
`backend/tools/requirements.txt`,
`backend/assets/ticket-templates/ticket-template.png`, `pyrightconfig.json`,
`scripts/serve-web.js`, `scripts/validate-skills.js`,
`.github/workflows/quality.yml`, `.githooks/pre-push`.

Template tiket (`assets/ticket-templates/*.png`) adalah bagian produk dan tetap
di-commit, sehingga render PDF berfungsi tanpa unggahan pengguna — dibuktikan
`npm run render:ticket-samples` yang menghasilkan 8 PDF di clone.

Font tiket **tidak** di-commit (Times New Roman berlisensi Microsoft).
`ticketFontService.js` menangani ini dengan fallback font standar PDF
(`Times-Roman`/`Times-Bold`) yang metriknya identik, sehingga tidak ada crash
maupun pergeseran tata letak di mesin tanpa font tersebut.

## 8. Environment variable

| Kategori | Variabel | Status |
|---|---|---|
| Wajib (backend menolak boot bila kosong) | `DATABASE_URL`, `JWT_SECRET` | Ada di `.env.example` |
| Penting untuk fungsi utama | `DIRECT_URL`, `ALLOWED_ORIGINS`, `CORS_ORIGIN`, `APP_PUBLIC_URL`, `STAFF_ACCESS_SECRET`, `STAFF_SESSION_TTL`, `PORT`, `HOST`, `NODE_ENV` | Ada di `.env.example` |
| Bootstrap Admin | `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `ADMIN_NAME`, `ADMIN_USERNAME`, `ADMIN_RESET_PASSWORD` | Ada di `.env.example` |
| Email (Brevo/SMTP) | `EMAIL_PROVIDER`, `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_REQUIRE_TLS`, `SMTP_USER`, `SMTP_PASS`, `EMAIL_FROM`, `EMAIL_FROM_NAME`, `EMAIL_ORGANIZER_FROM_DOMAINS` | Ada di `.env.example` |
| Email (opsional/fallback) | `RESEND_API_KEY`, `RESEND_API_URL`, `EMAIL_API_TIMEOUT_MS`, `EMAIL_REPLY_TO_ORGANIZER`, `EMAIL_RESEND_COOLDOWN_SECONDS`, `EMAIL_SEND_CLAIM_SECONDS`, `EMAIL_RETRY_BASE_DELAY_MS` | Ada (sebagian sebagai komentar) |
| **Belum ada di `.env.example`** | `TICKET_TOKEN_SECRET`, `TICKET_FONT_REGULAR`, `TICKET_FONT_BOLD`, `LOG_LEVEL`, `MAX_JSON_BODY`, `RATE_LIMIT_WINDOW_MS`, `RATE_LIMIT_AUTH_MAX`, `RATE_LIMIT_SCAN_MAX`, `RATE_LIMIT_GLOBAL_MAX`, `RATE_LIMIT_FORCE` | F-2 |

Semua variabel yang belum tercatat memiliki nilai default aman di
`src/config/env.js` / `ticketFontService.js` / `utils/logger.js`, sehingga
**tidak menghalangi pemulihan**. `TICKET_TOKEN_SECRET` dan `RATE_LIMIT_*`
setidaknya terdokumentasi pada tabel environment di `backend/README.md`;
`LOG_LEVEL` dan `TICKET_FONT_*` belum terdokumentasi di mana pun.

Tidak ada kredensial nyata pada `.env.example`: seluruh nilai berupa placeholder
(`your-anon-key`, `postgres:password@pooler-host`, `your-super-secret-jwt-secret`,
`replace-with-a-strong-unique-password`, `your-brevo-smtp-key`).
`backend/.env` tidak terlacak.

Flutter tidak memakai file `.env`; konfigurasinya lewat `--dart-define`
(didokumentasikan di `README.md` dan `backend/README.md`).

## 9. Pemulihan `backend/.venv`

Prosedur terdokumentasi di `backend/README.md` (bagian "Alat validasi manual")
dan header `tools/requirements.txt`:

```bash
cd backend
py -3.14 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r tools/requirements.txt
```

Hasil verifikasi di clone:

| Langkah | Hasil |
|---|---|
| `py -3.14 -m venv .venv_test` | **PASS** (Python 3.14 kini tersedia di mesin ini) |
| `pip install --dry-run -r tools/requirements.txt` di venv tersebut | **PASS** — resolusi paket berhasil |

Kesimpulan: venv memang **tidak perlu** masuk repository dan prosedur
pembuatannya benar. Namun isi `requirements.txt` belum mencakup seluruh modul
yang diimpor skrip (F-1).

## 10. Mekanisme `backend/storage/`

- `backend/storage/` **seluruhnya** di-ignore (`.gitignore:53`) dan tidak ada
  `.gitkeep`, sehingga direktori ini **tidak ada** pada clone baru.
- Pembuatan direktori dilakukan on-demand: `ticketDesignService.saveDesign`
  memanggil `fsp.mkdir(directory, { recursive: true })` sebelum menulis berkas
  (`src/services/ticketDesignService.js:481`). Di clone, jalur ini terbukti
  membuat `storage/ticket-designs/verify-event/` tanpa intervensi manual.
- `express.static` pada `/media` menunjuk direktori tersebut; server **tetap
  boot normal** walau direktori belum ada (terbukti: server menyala sebelum
  `storage/` terbentuk).
- Data desain milik pengguna tidak dapat dipulihkan dari Git: `file_path` di
  kolom `ticket_design` menunjuk berkas di disk server. Bila `storage/` hilang,
  desain lama akan 404 sementara baris database tetap ada.
- **Belum ada dokumentasi prosedur backup/restore `storage/`** (F-6). Yang
  terdokumentasi hanya `backend/backups/` (JSON database, via
  `scripts/backup-db-json.js`) — dan itu pun berstatus "manual" tanpa npm script.

## 11. Prosedur instalasi dan menjalankan dari clone baru

Perintah yang diuji persis seperti dokumentasi, dijalankan di clone:

| Langkah | Perintah | Hasil |
|---|---|---|
| Backend: dependency | `npm ci` | **PASS** — 224 paket, 22 s |
| Backend: env | `cp .env.example .env` | **PASS** |
| Backend: validasi schema | `npx prisma validate --schema prisma/schema.prisma` | **PASS** — schema valid |
| Backend: sintaks | `npm run check` | **PASS** — 67 file |
| Backend: format | `npm run format:check` | **PASS** |
| Backend: skill/dokumen | `npm run validate:skills` | **PASS** — 7 skill, 12 file Markdown |
| Backend: boot tanpa `.env` | `node server.js` | **PASS (gagal dengan benar)** — exit 1, pesan `Missing required environment variables: DATABASE_URL, JWT_SECRET` |
| Backend: boot dengan `.env` placeholder | `node server.js` (PORT=5099) | **PASS** — `Server running on http://0.0.0.0:5099`; `/health` → **503** karena host DB placeholder tidak resolve (`ENOTFOUND pooler-host`), bukan 500 |
| Backend: render tiket tanpa DB | `npm run render:ticket-samples` | **PASS** — 8 PDF + `manifest.json` |
| Flutter: dependency | `flutter pub get` | **PASS** — `Got dependencies!`, 3 s |
| Flutter: analisis | `flutter analyze --no-fatal-infos` | **PASS** — `No issues found!` (7,6 s) |
| Flutter: test | `flutter test --concurrency=1` | **PASS** — 150 test, `All tests passed!` |
| Python: venv + resolusi | `py -3.14 -m venv` + `pip install --dry-run` | **PASS** |

Catatan eksekusi: `flutter test` dengan konkurensi default gagal karena
**kehabisan memori Dart VM** pada mesin pengujian (`zone.cc: Out of memory`),
bukan karena kegagalan test. Dengan `--concurrency=1` seluruh 150 test lulus.
Ini batasan environment, bukan cacat repository; mesin dengan RAM lebih besar
tidak memerlukannya.

## 12. Masalah yang ditemukan

### F-1 (Sedang, hanya tooling) — `tools/requirements.txt` tidak lengkap

Tiga skrip di `backend/tools/` mengimpor modul yang tidak tercatat:

| Berkas | Import di luar requirements |
|---|---|
| `decode_ticket_qr.py` | `pypdfium2` (baris 37) |
| `export_ticket_templates.py` | `pypdfium2` (baris 16) |
| `compare_ticket_render.py` | `pypdfium2` (baris 22), `PIL`/Pillow (baris 23) |

`requirements.txt` hanya memuat PyMuPDF, opencv-python-headless, dan numpy.
`pip install --dry-run` pada venv baru membuktikan `pypdfium2` dan `Pillow`
**tidak** akan terpasang (daftar "Would install" tidak memuatnya).

**Dampak:** perintah yang didokumentasikan di `backend/README.md:359` dan
`backend/README.md:376` (`py tools/export_ticket_templates.py`,
`py tools/compare_ticket_render.py --all`) gagal dengan `ModuleNotFoundError`
pada clone baru yang mengikuti prosedur resmi. Validasi QR/PDF manual tidak
dapat direproduksi. **Tidak** memengaruhi runtime backend, Flutter, atau CI
(CI tidak menjalankan skrip Python). `render_ticket_pdf.py` tetap berjalan
karena hanya butuh PyMuPDF.

Kemungkinan akar masalah: pembersihan sebelumnya menghapus `Pillow` dari
requirements dengan alasan satu-satunya pemakainya `_verify-out/make_artwork.py`
sudah tidak ada, padahal `compare_ticket_render.py` juga memakainya; dan
migrasi renderer ke `pypdfium2` tidak diikuti pembaruan requirements.

### F-2 (Rendah) — `.env.example` belum mencakup semua variabel opsional

Belum ada sama sekali: `TICKET_TOKEN_SECRET`, `TICKET_FONT_REGULAR`,
`TICKET_FONT_BOLD`, `LOG_LEVEL`, `MAX_JSON_BODY`, `RATE_LIMIT_WINDOW_MS`,
`RATE_LIMIT_AUTH_MAX`, `RATE_LIMIT_SCAN_MAX`, `RATE_LIMIT_GLOBAL_MAX`,
`RATE_LIMIT_FORCE`. `SMTP_ALLOW_LOCAL_RELAY` hanya muncul sebagai komentar,
bukan baris yang dapat diisi.

**Dampak:** pengembang baru tidak tahu variabel ini ada, sehingga produksi
berpotensi memakai `JWT_SECRET` sebagai secret token QR (fallback) atau tidak
mengatur rate limit sesuai kebutuhan. Tidak menghalangi boot karena semua punya
default.

### F-3 (Rendah) — perbaikan `.gitignore` dan laporan audit belum di-commit

`git status` proyek utama menunjukkan `M apps/.gitignore` dan
`?? docs/AUDIT_UKURAN_PROYEK.md`. Clone dari GitHub belum memuat keduanya
(diverifikasi: `apps/.gitignore` di clone tidak memiliki pola
`/android/.gradle/`).

**Dampak:** clone baru tetap menghasilkan direktori cache Gradle/Kotlin sebagai
untracked noise di `git status`, dan laporan optimasi tidak tersedia bagi tim.
Tidak memengaruhi kemampuan menjalankan aplikasi.

### F-4 (Rendah) — `backend/README.md` tidak sinkron dengan kondisi aktual

- Struktur folder menyebut "9 migration aktif", aktualnya **13**.
- Daftar struktur tidak memuat `tools/`, `assets/`, dan `storage/`, padahal
  ketiganya ada dan berperan (alat validasi, template tiket, data runtime).

**Dampak:** dokumentasi menyesatkan saat onboarding; khususnya `storage/`
tidak dijelaskan sebagai data runtime yang perlu diperlakukan khusus (F-6).

### F-5 (Rendah) — `docs/AUDIT_UKURAN_PROYEK.md` memuat klaim yang tidak akurat

- Menyebut `backend/test/ticket_qr_scannability.test.js` dan "ikut `npm test`".
  Faktanya: direktori `backend/test/` **tidak ada** dan `package.json` **tidak
  memiliki script `test`** (dikonfirmasi di clone maupun proyek utama).
- Menyebut "Python 3.14 belum tersedia di mesin ini (hanya 3.11.6)". Faktanya
  `py -0p` kini mendaftarkan 3.14, 3.13, 3.12, dan 3.11.

**Dampak:** pembaca dapat mencari test backend yang tidak ada, dan dasar
keputusan mempertahankan `backend/.venv` (386,5 MB) menjadi tidak relevan lagi.

### F-6 (Rendah–Sedang, operasional) — belum ada prosedur backup/restore `backend/storage/`

`storage/` di-ignore penuh, dibuat otomatis, tetapi tidak ada dokumentasi cara
memindahkan atau memulihkan isinya. `file_path` desain tiket di database
menunjuk berkas yang tidak ikut Git.

**Dampak:** pada mesin/redeploy baru, desain tiket milik pengguna hilang
(HTTP 404 pada `/media/...`) sementara baris database tetap menunjuk berkas
tersebut; render tiket event lama dapat kehilangan latar desain. Ini murni
risiko operasional data, bukan cacat kode.

### F-7 (Info) — `flutter pub get` membuat file registrant plugin tampak berubah

Setelah `flutter pub get`, `git status` menandai `generated_plugin_registrant.*`
dan `generated_plugins.cmake` untuk linux/macos/windows sebagai `M`. Diff
sebenarnya **0 baris** — hanya konversi line ending (CRLF) di Windows.
`.gitattributes` hanya memaku `.githooks/pre-push`.

**Dampak:** noise pada `git status` di Windows. Tidak memengaruhi build/test.

### F-8 (Info) — konfigurasi IDE lokal tidak ikut clone

`.vscode/` di-ignore (0 file terlacak), sementara `pyrightconfig.json` (terlacak)
menunjuk `backend/.venv` yang belum ada setelah clone.

**Dampak:** Pylance memberi peringatan sampai venv dibuat. Tidak menghalangi
kerja; `pyrightconfig.json` sengaja di-commit agar konfigurasi analisis konsisten.

### F-9 (Info) — `backend/.venv` (386,5 MB) masih ada secara lokal

Sudah di-ignore dengan benar dan tidak masuk repo. Kini dapat dipulihkan karena
Python 3.14 tersedia, sehingga alasan mempertahankannya (F-5) sudah tidak berlaku.

### F-10 (Info) — `scripts/backup-db-json.js` tanpa npm script

Didokumentasikan sebagai "manual" di `backend/README.md:162`; `backend/backups/`
sudah di-ignore dengan benar. Hanya ketidakseragaman tooling.

## 13. Rekomendasi perbaikan

Diurutkan berdasarkan rasio manfaat/risiko. Semua bersifat konfigurasi atau
dokumentasi; **tidak ada yang menyentuh database, migration, API, atau UI**.

| Prioritas | Tindakan | Alasan |
|---|---|---|
| 1 | Tambahkan `pypdfium2` dan `Pillow` ke `backend/tools/requirements.txt`, lalu perbarui header komentar daftar paket | Menutup F-1; membuat perintah validasi di `backend/README.md` benar-benar dapat dijalankan |
| 2 | Commit `apps/.gitignore` (pola Gradle/Kotlin) dan `docs/AUDIT_UKURAN_PROYEK.md` | Menutup F-3; hasil optimasi baru berlaku bagi seluruh tim |
| 3 | Tambahkan bagian singkat di `backend/README.md` tentang `backend/storage/`: di-ignore, dibuat otomatis, dan **wajib** di-backup/restore manual bersama database | Menutup F-6; mencegah kehilangan desain tiket saat pindah mesin/redeploy |
| 4 | Lengkapi `.env.example` dengan variabel opsional F-2 (minimal `TICKET_TOKEN_SECRET`, `RATE_LIMIT_*`, `LOG_LEVEL`, `MAX_JSON_BODY`, `TICKET_FONT_*`) sebagai baris komentar berisi default | Menutup F-2 tanpa mengubah perilaku |
| 5 | Selaraskan `backend/README.md`: jumlah migration 13, tambahkan `tools/`, `assets/`, `storage/` pada struktur folder | Menutup F-4 |
| 6 | Perbaiki klaim pada `docs/AUDIT_UKURAN_PROYEK.md` (test backend yang tidak ada, ketersediaan Python 3.14) | Menutup F-5 |
| 7 | Opsional: pin versi Python (`==`) atau tambahkan `requirements.lock` hasil `pip freeze` | Membuat render PDF/QR deterministik antar waktu |
| 8 | Opsional: tambahkan pola `apps/*/flutter/generated_*` ke `.gitattributes` atau hentikan pelacakan file generated tersebut | Menghilangkan noise F-7 (perlu keputusan tim, karena menyentuh file platform) |
| 9 | Opsional: tambahkan script `backup:db` di `package.json` | Menyeragamkan tooling F-10 |

Rekomendasi 1–6 tidak mengubah kontrak API, schema, maupun perilaku aplikasi,
sehingga dapat dikerjakan tanpa gate FINISHING.

## 14. Batasan pengujian

1. Pengujian dijalankan pada **Windows** dengan Node.js 22.17.1 dan Flutter
   versi lokal. CI memakai Ubuntu + Flutter 3.47.9; perbedaan platform
   (line ending, font sistem) belum diuji ulang di sini.
2. Database diuji hanya sampai batas konektivitas: `.env` memakai placeholder,
   sehingga `/health` mengembalikan **503** (`ENOTFOUND pooler-host`). Login,
   order, pembayaran, penerbitan tiket, email, dan check-in **tidak** diuji
   karena memerlukan kredensial Supabase sungguhan dan dilarang memakai data
   nyata (AGENTS.md §8).
3. Migration tidak dijalankan (`prisma migrate deploy` tidak dieksekusi) — hanya
   `prisma validate`. Penerapan migration tetap wewenang FINISHING.
4. `flutter test` default-konkurensi gagal karena OOM pada mesin ini; hasil
   150 test lulus diperoleh dengan `--concurrency=1`.
5. Build rilis (`flutter build apk`, `flutter build web`) tidak diulang pada
   clone ini; kelayakan build sudah tercatat pada audit sebelumnya dan
   dikonfirmasi tidak berubah karena tidak ada perubahan source.
6. Uji UI/perangkat nyata (kamera QR, responsivitas browser) tidak dijalankan.
7. Seluruh artefak uji berada di direktori sementara dan tidak disalin ke
   proyek utama.
