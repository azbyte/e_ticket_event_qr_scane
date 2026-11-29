# Audit dan optimasi ukuran folder proyek

Dokumen ini mencatat audit ukuran penyimpanan repository E-Ticket Event & QR
Scanner, tindakan pembersihan yang dijalankan, serta hasil validasinya. Tidak ada
source code, aset, konfigurasi, migration, maupun perilaku aplikasi yang diubah.
Satu-satunya perubahan yang tercatat di Git adalah penambahan pola `.gitignore`
untuk cache Gradle/Kotlin.

## 1. Ringkasan hasil

| Ukuran | Sebelum | Sesudah |
|---|---|---|
| Byte | 5.693.836.567 | 754.458.714 |
| GB | 5,303 | 0,703 |
| MB | 5.693,8 | 754,5 |

- **Total pengurangan: 4.939,4 MB (4,60 GB)**
- **Persentase pengurangan: 86,75%**
- Ukuran akhir didominasi dependency terpasang (`backend/node_modules` 305,8 MB
  dan `backend/.venv` 386,5 MB), bukan artefak build.

## 2. Metode pengukuran

- Dijalankan di working tree lokal (Windows), menghitung seluruh file termasuk
  direktori tersembunyi dan file yang di-ignore Git.
- Ukuran per folder dihitung rekursif dengan `Get-ChildItem -Recurse -Force` +
  `Measure-Object Length -Sum`; file terbesar diurutkan menurun.
- Duplikat dideteksi dengan hash MD5 pada file > 1 KB, mengecualikan
  `node_modules`, `.venv`, `.dart_tool`, `build`, dan `.git`.
- Status "di-ignore" diverifikasi dengan `git check-ignore -v`, bukan diasumsikan
  dari nama folder.

## 3. Kondisi awal (5,303 GB)

### 3.1 Ukuran per folder tingkat atas

| Folder | Ukuran | Isi |
|---|---|---|
| `apps/` | 4.674,8 MB | Proyek Flutter (source 1,8 MB, sisanya artefak build) |
| `backend/` | 740,6 MB | API Node.js + dependency + venv Python alat verifikasi |
| `.git/` | 10,0 MB | Riwayat repository (dipertahankan) |
| `docs/` | 3,2 MB | Dokumentasi |
| `task/` | 1,3 MB | Arsip historis tugas (dipertahankan sesuai `AGENTS.md`) |

### 3.2 Rincian dua folder dominan

`apps/` — 4.674,8 MB:

| Item | Ukuran | Keterangan |
|---|---|---|
| `apps/build/` | 3.585,5 MB | Output Flutter/Gradle: `app/` 3.090,5 MB, `test_cache/` 145,6 MB, `web/` 41,4 MB, 4 berkas `.cache.dill.track.dill` @ 53–69 MB |
| `apps/.dart_tool/` | 1.074,4 MB | `flutter_build/` 971,5 MB (8 build lama, tiap `app.dill` 33–69 MB), `hooks_runner/` 96,2 MB, `chrome-device/` 6,7 MB |
| `apps/android/.gradle/` | 12,3 MB | Cache Gradle tingkat proyek |
| `apps/lib/`, `test/`, `web/`, platform lain | < 3 MB | Source code dan konfigurasi |

`backend/` — 740,6 MB:

| Item | Ukuran | Keterangan |
|---|---|---|
| `backend/.venv/` | 386,5 MB | Virtualenv Python untuk alat verifikasi manual (`cv2` 125,8 MB, `pymupdf` 104,4 MB, `onnxruntime` 52,5 MB) |
| `backend/node_modules/` | 344,1 MB | Dependency runtime + Prisma CLI |
| `backend/node_modules/.cache/` | 38,3 MB | Cache unduhan engine Prisma |
| `backend/storage/` | 9,1 MB | Unggahan desain tiket (data runtime) |
| `backend/src/`, `assets/`, `prisma/`, `scripts/` | < 1 MB | Source, template tiket, schema, dan migration |

### 3.3 Klasifikasi penyimpanan

| Kategori | Ukuran | Bisa dibuat ulang |
|---|---|---|
| Hasil build / artefak | ± 4.659,9 MB | Ya (`flutter build`, `flutter test`) |
| Cache (pub, Gradle, Prisma, browser) | ± 1.131,9 MB | Ya |
| Dependency terpasang | 730,6 MB | Ya (`flutter pub get`, `npm ci`, `pip install -r`) |
| Source code + konfigurasi | ± 3,5 MB | Tidak (harus dipertahankan) |
| Data runtime (`storage/`) | 9,1 MB | Tidak (milik pengguna) |
| Riwayat Git | 10,0 MB | Tidak (harus dipertahankan) |
| Dokumentasi + arsip tugas | 4,5 MB | Tidak |

### 3.4 Tiga puluh file terbesar (kondisi awal)

| # | Ukuran | File |
|---|---|---|
| 1 | 377,0 MB | `apps/build/app/intermediates/merged_native_libs/debug/.../arm64-v8a/libflutter.so` |
| 2 | 371,9 MB | `.../merged_native_libs/debug/.../x86_64/libflutter.so` |
| 3 | 332,7 MB | `.../merged_native_libs/debug/.../armeabi-v7a/libflutter.so` |
| 4 | 237,1 MB | `.../debug/.../arm64-v8a/libVkLayer_khronos_validation.so` |
| 5 | 194,3 MB | `apps/build/app/outputs/flutter-apk/app-debug.apk` |
| 6 | 194,3 MB | `apps/build/app/outputs/apk/debug/app-debug.apk` |
| 7 | 158,3 MB | `.../merged_native_libs/release/.../x86_64/libflutter.so` |
| 8 | 157,5 MB | `.../merged_native_libs/release/.../arm64-v8a/libflutter.so` |
| 9 | 144,6 MB | `.../merged_native_libs/release/.../armeabi-v7a/libflutter.so` |
| 10 | 85,9 MB | `backend/.venv/Lib/site-packages/cv2/cv2.pyd` |
| 11 | 74,0 MB | `apps/build/app/outputs/flutter-apk/app-release.apk` |
| 12 | 74,0 MB | `apps/build/app/outputs/apk/release/app-release.apk` |
| 13 | 68,8 MB | `apps/build/app/intermediates/assets/debug/.../kernel_blob.bin` |
| 14 | 68,8 MB | `apps/.dart_tool/flutter_build/677191e5.../app.dill` |
| 15 | 68,8 MB | `apps/build/app/intermediates/flutter/debug/.../kernel_blob.bin` |
| 16 | 68,8 MB | `apps/build/daeebc7a....cache.dill.track.dill` |
| 17 | 68,8 MB | `apps/.dart_tool/flutter_build/5d2cdd89.../app.dill` |
| 18 | 68,7 MB | `apps/.dart_tool/flutter_build/a9f9647b.../app.dill` |
| 19 | 68,7 MB | `apps/build/35a8156d....cache.dill.track.dill` |
| 20 | 68,5 MB | `apps/build/c4eb91b3....cache.dill.track.dill` |
| 21 | 68,5 MB | `apps/.dart_tool/flutter_build/4a085aa3.../app.dill` |
| 22 | 53,1 MB | `apps/build/11d39eea....cache.dill.track.dill` |
| 23 | 50,9 MB | `apps/build/test_cache/build/35a8156d....dill` |
| 24 | 47,7 MB | `apps/build/test_cache/build/daeebc7a....dill` |
| 25 | 47,0 MB | `apps/build/test_cache/build/d965b657....dill` |
| 26 | 42,0 MB | `apps/.dart_tool/flutter_build/96dd684b.../app.dill` |
| 27 | 39,3 MB | `backend/.venv/Lib/site-packages/cv2/opencv_videoio_ffmpeg510_64.dll` |
| 28 | 38,2 MB | `.../stripped_native_libs/debug/.../x86_64/libflutter.so` |
| 29 | 37,0 MB | `.../stripped_native_libs/debug/.../arm64-v8a/libflutter.so` |
| 30 | 33,7 MB | `apps/.dart_tool/flutter_build/b6618b50.../app.dill` |

Seluruh 29 dari 30 file terbesar adalah artefak build Flutter/Gradle; satu
lainnya (`cv2.pyd`) adalah bagian virtualenv Python alat verifikasi.

## 4. Tindakan yang dijalankan

| Item | Ukuran | Fungsi | Status | Aman dihapus | Dibuat ulang oleh |
|---|---|---|---|---|---|
| `apps/build/` | 3.585,5 MB | Output build Flutter Web/Android, termasuk APK debug/release lama dan cache `.dill` | Di-ignore Git | Ya | `flutter build web`, `flutter build apk` |
| `apps/.dart_tool/` | 1.074,4 MB | Cache `flutter pub` dan 8 build lama (`flutter_build/`), `hooks_runner/`, profil Chrome | Di-ignore Git | Ya | `flutter pub get` + build berikutnya |
| `apps/android/.gradle/` | 12,3 MB | Cache Gradle tingkat proyek | Di-ignore Git | Ya | Build Android berikutnya |
| `apps/android/.kotlin/` | 0,8 KB | Sesi compiler Kotlin | Di-ignore Git | Ya | Build Android berikutnya |
| `apps/.idea/`, `*.iml` (2 file) | 4,7 KB | Metadata IDE | Di-ignore Git | Ya | IDE saat proyek dibuka |
| `backend/node_modules/.cache/` | 38,3 MB | Cache unduhan engine Prisma | Di-ignore Git | Ya | Perintah Prisma berikutnya |

Setelah validasi build dijalankan (bagian 6), artefak yang terbentuk kembali
dibersihkan lagi: `flutter clean` (menghapus `build/` dan `.dart_tool/`),
`android/.gradle/` (9,3 MB hasil build validasi), lalu `flutter pub get` agar
proyek tetap siap dijalankan. Kondisi akhir: `apps/` 2,6 MB dengan `.dart_tool/`
0,03 MB (hanya metadata paket).

## 5. Yang dipertahankan dan alasannya

| Item | Ukuran | Alasan dipertahankan |
|---|---|---|
| `backend/.venv/` | 386,5 MB | Virtualenv alat verifikasi QR/tiket (`backend/tools/*.py`). Dirujuk `backend/README.md` (perintah `py -3.14 -m venv .venv`), `.vscode/settings.json` (`python.defaultInterpreterPath`), dan `pyrightconfig.json`. Python 3.14 belum tersedia di mesin ini (hanya 3.11.6), sehingga menghapusnya mematikan alur verifikasi manual tanpa jaminan pemulihan cepat. Kandidat pembersihan opsional (bagian 8). |
| `backend/node_modules/` | 305,8 MB | Dependency runtime backend; server tidak dapat dijalankan tanpanya. Tidak dihapus karena `npm ci` akan memulihkan ukuran yang sama. |
| `backend/storage/` | 9,1 MB | Unggahan desain tiket milik pengguna; `file_path` desain disimpan di database sehingga penghapusan berisiko merusak render tiket. |
| `backend/prisma/` | 0,1 MB | Schema dan seluruh riwayat migration (tidak diubah, tidak dihapus). |
| `backend/.env`, `.env.example` | < 1 KB | Konfigurasi environment (tidak diubah, isinya tidak ditampilkan). |
| `.git/` | 10,0 MB | Riwayat repository. |
| `task/` | 1,3 MB | Arsip historis; dipertahankan sesuai `AGENTS.md`. |
| `apps/lib/` (179 file Dart), `test/` (13 file), `web/`, `android/`, `ios/`, `macos/`, `windows/`, `linux/` | 2,6 MB | Source code, aset, dan konfigurasi platform. |

## 6. Hasil validasi

| Pemeriksaan | Perintah | Hasil |
|---|---|---|
| Resolusi dependency Flutter | `flutter pub get` | PASS — `Got dependencies!` |
| Analisis statis Flutter | `flutter analyze --no-fatal-infos` | PASS — `No issues found!` (sebelum dan sesudah `flutter clean`) |
| Unit/widget test Flutter | `flutter test` | PASS — 150 test, `All tests passed!` |
| Sintaks backend | `npm run check` | PASS — 67 file JavaScript |
| Format backend | `npm run format:check` | PASS |
| Validasi skill/dokumen | `npm run validate:skills` | PASS — 7 skill, 12 file Markdown |
| Schema Prisma (tanpa perubahan DB) | `npm run prisma:validate` | PASS — schema valid |
| Build Flutter Web | `flutter build web --release` | PASS — `Built build\web` (50 s) |
| Build Android debug | `flutter build apk --debug` | PASS — `app-debug.apk` (113 s) |
| Build Android release | `flutter build apk --release` | PASS — `app-release.apk` 74,0 MB (180 s) |
| Runtime backend | `node server.js` (PORT=5099) | PASS — `/health` → 200 `{"database":"connected"}` |
| Middleware/validasi backend | `POST /api/auth/login` body kosong | PASS — 400 (validasi berjalan, bukan 500) |
| Status Git | `git status --short` | Bersih kecuali `apps/.gitignore` (perubahan yang disengaja) |

Catatan validasi:

- `flutter test` menjalankan 150 test yang mencakup navigasi aplikasi, layar
  autentikasi (login/register, layout responsif, keyboard, skala teks), dashboard
  organizer, registrasi peserta publik, detail event, daftar peserta, alur
  undangan staf, notifikasi, dan kontrak service registrasi.
- Build Web dan Android membuktikan konfigurasi platform, plugin
  (`mobile_scanner`, `image_picker`, `flutter_secure_storage`, `url_launcher`),
  serta tree-shaking font tetap berjalan.
- Uji runtime backend hanya mencakup boot server, koneksi database, dan satu
  endpoint validasi. Alur fitur penuh (login nyata, order, pembayaran, penerbitan
  tiket, email, QR/check-in) tidak diuji ulang karena tidak ada perubahan pada
  source, API, maupun database — lihat batasan di bagian 9.
- Saat boot, backend otomatis menguji koneksi transport email ke penyedia yang
  dikonfigurasi di `.env` (perilaku bawaan aplikasi, bukan tindakan audit).


## 7. Perubahan `.gitignore`

Satu-satunya perubahan yang tercatat Git — `apps/.gitignore`:

```
# Cache Gradle/Kotlin tingkat proyek (dibuat ulang saat build berikutnya)
/android/.gradle/
/android/.kotlin/
.kotlin/
```

Pola lain sudah tercakup sebelumnya: `/build/` dan `.dart_tool/`
(`apps/.gitignore`), `node_modules/` (`backend/.gitignore`), `.venv/`, `.idea/`,
`*.iml`, `*.log`, `backend/storage/`, `backend/_verify-out/`, `__pycache__/`
(`.gitignore` akar). Tidak ada artefak build atau cache yang masuk repository,
sehingga tidak diperlukan `git rm --cached`.

## 8. Temuan yang belum dieksekusi (proposal)

Item berikut sengaja **tidak** dihapus karena berisiko menyentuh kontrak
tooling/kerja tim. Semuanya sudah diverifikasi penggunaannya.

| Item | Ukuran | Temuan | Rekomendasi |
|---|---|---|---|
| `backend/.venv/` | 386,5 MB | Virtualenv alat verifikasi manual. Tidak dibutuhkan runtime Node. | Hapus hanya bila alur verifikasi QR/PDF tidak dipakai lagi. Pemulihan: `cd backend; py -3.14 -m venv .venv; .\.venv\Scripts\python.exe -m pip install -r tools/requirements.txt`. Perlu Python 3.14 (di mesin ini hanya 3.11.6). |
| `node_modules/@prisma/client` + `node_modules/.prisma` | 73,2 + 25,7 MB | Tidak ada `require('@prisma/client')` di seluruh `backend/src`, `backend/scripts`, maupun `server.js`; runtime memakai `pg`. | Kandidat kuat, tetapi terikat script `prisma:generate` dan alur migration Prisma. Keputusan diserahkan ke penanggung jawab FINISHING. |
| `node_modules/@supabase/supabase-js` | 7,5 MB | Nol referensi. `backend/src/config/supabase.js` adalah shim deprecated yang hanya meneruskan `query`/`getOne` dari `config/db`. | Boleh dihapus bersama pembersihan legacy `src/models/*.js` + `config/supabase.js` (satu paket perubahan). |
| `morgan` | < 1 MB | Nol referensi; logging HTTP memakai logger JSON internal. | Boleh dihapus saat ada perubahan `package.json` lain. |
| `backend/storage/ticket-designs/verify-*` | 8,1 MB | Artefak sintetis dari `scripts/render-ticket-samples.js` (112 + 54 + 9 + 4 file, sebagian identik). Tidak menyentuh database. | Aman dibersihkan; dibuat ulang oleh script verifikasi. Tidak dihapus karena berada di direktori data runtime dan nilainya kecil. |
| Duplikat konten | 17 grup | Seluruhnya di dalam `backend/storage/ticket-designs/verify-*` (gambar uji identik). Tidak ada duplikat di source code, aset, atau konfigurasi. | Ikut bersih bila `verify-*` dibersihkan. |

Catatan dependency Flutter: seluruh 10 dependency `pubspec.yaml` terpakai —
`provider` (21 impor), `http` (3), `qr_flutter` (2), `flutter_secure_storage` (2),
`url_launcher`, `mobile_scanner`, `image_picker`, `web`, `flutter_web_plugins`
masing-masing 1. `cupertino_icons` tidak diimpor langsung, tetapi tetap
dipertahankan: kontrak bawaan template, ikut tree-shaking (257.628 → 1.472 byte
pada build Web), dan biaya runtime nol.

Dependency backend yang terverifikasi terpakai: `bcryptjs` (2 referensi),
`cors` (1), `dotenv` (10), `express` (6), `express-async-handler` (26),
`express-rate-limit` (1), `express-validator` (2), `helmet` (1),
`jsonwebtoken` (4), `nodemailer` (1), `pdfkit` (2), `pg` (3), `qrcode` (1).

## 9. Batasan dan risiko yang tersisa

1. Cache dan artefak build akan terbentuk kembali saat `flutter run`,
   `flutter test`, atau `flutter build` dijalankan. Untuk menjaga ukuran tetap
   kecil, bersihkan berkala dengan `cd apps; flutter clean`.
2. Pengujian UI/perangkat nyata (kamera scanner QR di Android, responsivitas di
   browser sungguhan) tidak dijalankan di sesi ini; build dan widget test
   membuktikan kompilasi serta perilaku komponen, bukan integrasi perangkat.
3. Alur end-to-end yang menyentuh data sungguhan (login, order, pembayaran,
   penerbitan tiket, pengiriman email, check-in) tidak diuji ulang karena audit
   ini tidak mengubah source, API, schema, maupun konfigurasi. Bukti kelayakan
   runtime: server menyala, database terhubung, validasi endpoint berjalan.
4. `backend/.venv` masih menjadi penyumbang ukuran terbesar (386,5 MB). Bila
   diputuskan dibersihkan, ukuran proyek turun ke ± 368 MB (pengurangan total
   ± 93,5%).
5. Migration, schema, data `storage/`, dan konfigurasi environment tidak
   disentuh. Tidak ada perintah database yang dijalankan selain `SELECT 1` pada
   health check dan `prisma validate` (read-only).
