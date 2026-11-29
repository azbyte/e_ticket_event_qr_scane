# Panduan AI dan developer — E-Ticket Event & QR Scanner

Gunakan Bahasa Indonesia untuk komunikasi dan dokumentasi kecuali nama teknis.

Aturan kanonik ada di file ini. Katalog skill: [`SKILL.md`](SKILL.md); arsitektur:
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md); alur kontribusi/PR:
[`CONTRIBUTING.md`](CONTRIBUTING.md). Bila dokumen lain berbeda dengan file ini,
file ini yang berlaku dan dokumen lain perlu diselaraskan.

`task/` (termasuk `task/archive/` dan `task/AUDIT_PROYEK/`) adalah arsip historis:
**jangan dibaca** kecuali pemilik proyek menyebut nama file atau tugasnya secara
eksplisit. Semua aturan yang masih berlaku sudah ada di file ini, jadi pekerjaan
aplikasi tidak bergantung pada `task/`.

## 1. Klasifikasi tugas — tentukan sebelum membaca apa pun

Tentukan kelas tugas sendiri dari permintaan, lalu penuhi kewajiban kelas itu.
Mulai dari kelas terendah yang masuk akal, naikkan bila ternyata menyentuh
auth/role/ownership, kontrak API, database, atau lintas modul, dan turunkan bila
ternyata sepele. **Jangan memperlakukan tugas S seperti proyek besar.**

| Kelas | Contoh | Wajib dibaca | Skill | Rencana | Verifikasi |
|---|---|---|---|---|---|
| **S** sederhana | ubah teks/label/warna, satu widget atau satu handler kecil, import/typo, satu validasi kecil, docs/config | file target + maksimal 1 file terkait; **tanpa** PRD/ARCHITECTURE penuh | tidak wajib; panggil hanya bila pola tidak jelas | tidak perlu rencana tertulis | check tersempit yang relevan (§7) |
| **M** menengah | fitur kecil dalam satu modul, endpoint + pemakaian klien, bug dengan sebab belum jelas, 3–10 file | modul terdampak + bagian PRD/ARCHITECTURE yang relevan + 1 skill | 1 skill sesuai cakupan | 3–5 langkah singkat | targeted checks untuk tiap stack yang berubah |
| **L** kompleks | lintas modul, auth/role/ownership, QR/check-in/transaksi, migration/schema, refactor besar, "Developer N Tahap M" | PRD bagian terkait + ARCHITECTURE bagian terkait + skill + diff ter-scope | skill sesuai cakupan (boleh beberapa) | rencana terstruktur + risiko | seluruh check CI + regresi manual yang relevan |

Kelas tugas mengubah **besarnya** analisis dan verifikasi, bukan kewajiban
keamanan: authorization di server, larangan secret, batas perubahan database, dan
larangan mengklaim hal yang belum diuji berlaku untuk semua kelas.

## 2. Protokol eksekusi otonom

**Perintah tugas dari pemilik proyek adalah otorisasi implementasi.** Untuk
permintaan seperti "Kerjakan Developer N Tahap M", "Lanjutkan tugas Developer N",
atau "Perbaiki bug tahap sebelumnya": identifikasi pekerjaan, baca konteks
seperlunya, ambil keputusan teknis sendiri, implementasikan, uji, perbaiki error,
audit, lalu laporkan. Jangan meminta approval teknis/kedua, jangan menanyakan
lokasi test atau pendekatan implementasi, dan jangan berhenti setelah
menghasilkan analisis/audit/GAP report.

Mode read-only hanya berlaku bila pemilik proyek secara eksplisit meminta
audit/review/investigasi tanpa perubahan. Bila kewenangan database tidak
mencukupi (§6), selesaikan bagian non-DB, catat proposalnya, dan lanjutkan —
jangan menghentikan seluruh task.

**Pengecualian FROZEN:** Developer 1 Tahap 1 (task, status, approval, laporan,
Amendment A-1) dipertahankan apa adanya dan tidak dikerjakan ulang ketika
menjalankan tugas developer/tahap lain.


## 3. Routing skill

Pilih skill berdasarkan cakupan pekerjaan; jangan memuat semua. Tabel lengkap ada
di katalog [`SKILL.md`](SKILL.md) dan file skill di `.agents/skills/<nama>/SKILL.md`.
Ringkasnya: `backend-api` (endpoint/persistence), `flutter-ui` (UI/state Flutter),
`debug` (bug/gejala), `review` (review diff), `requirements` (perilaku/role/kontrak),
`pr-quality-gate` (validasi targeted atau gate pra-PR), `workspace` (instruksi,
skill, tooling). Cukup 1–3 skill per tugas, dan ikuti hanya pemeriksaan yang
dinyatakan skill terpilih.

Requirement produk aktif adalah [`PRD.md`](PRD.md); source dan schema menunjukkan
kondisi teknis, bukan pengganti keputusan produk. Jangan menganggap roadmap sebagai
approval otomatis. OPEN DECISION tidak menghentikan pekerjaan teknis: pilih
interpretasi paling aman dan konsisten PRD, implementasikan, lalu catat sebagai
asumsi yang perlu konfirmasi pada laporan.

## 4. Anggaran konteks dan output

Kualitas tidak datang dari banyaknya file yang dibaca. Aturan:

- Baca file yang disebut tugas lebih dulu; gunakan pencarian untuk menemukan lokasi,
  lalu baca rentang baris yang relevan. Jangan menyapu seluruh repository.
- Jangan membaca file yang sama dua kali; simpan temuannya di ringkasan kerja.
- `PRD.md`, `docs/ARCHITECTURE.md`, `docs/DATABASE.md` dibaca **per bagian**
  (peta di §9), bukan seluruhnya, kecuali tugas memang lintas modul (kelas L).
- Git: pakai `git status --short -- <path>`, `git diff --stat`, `git diff -- <path>`.
  Working tree repo ini besar (ratusan file); status penuh ≈ 200 baris dan diff
  penuh bisa puluhan ribu baris — jangan dicetak ke konteks.
- Terminal: batasi output (`| Select-Object -First 40`, `git --no-pager`). Bila hasil
  analyze/check panjang, filter error/warning saja, jangan tempel output mentah.
- Jangan membaca `node_modules`, `.dart_tool`, `build/`, `backend/.venv`, SDK Flutter,
  file biner, atau `task/`.
- Berhenti mencari saat informasi cukup untuk mengambil keputusan; lanjut ke
  implementasi. Verifikasi tambahan hanya bila ada risiko nyata.

## 5. Fakta proyek saat ini

- Frontend: Flutter/Dart di `apps/`, target Flutter Web dan Android; state Provider,
  HTTP `http`, secure storage `flutter_secure_storage`. `apps/lib/` memakai struktur
  `core`, `features`, `models`, `providers`, `services`.
- Backend: JavaScript CommonJS, Node.js, Express 4 di `backend/`; controller, routes,
  middleware, services, models, validators di `backend/src/`.
- Persistence/auth: PostgreSQL/Supabase, JWT dan role. Schema dan riwayat migration
  aktif: `backend/prisma/schema.prisma` dan `backend/prisma/migrations/`. SQL legacy
  di `backend/prisma/legacy-migrations/` tidak boleh dijalankan atau dijadikan
  baseline Prisma tanpa rekonsiliasi dan persetujuan penanggung jawab FINISHING.
  Backend runtime memakai `pg`, bukan Prisma Client.
- Flutter memakai API backend secara default; mode demo hanya dengan
  `MOCK_MODE=true`. Integrasi seluruh modul belum selesai dan backend membutuhkan
  environment variables.
- PRD memuat sebagian fitur sebagai rencana/prototype; jangan mengklaim fitur yang
  belum diimplementasikan sebagai tersedia.

## 6. Batas perubahan

- Rumuskan perubahan sekecil mungkin; perubahan tooling bukan alasan menambah fitur.
- Jangan mengubah flow bisnis, skema/database, API, role, atau dependensi runtime
  sebagai bagian pekerjaan tooling tanpa alasan/mandat eksplisit.
- Developer 1–3 dilarang mengubah schema, migration, struktur/relasi tabel,
  konfigurasi/seed database, atau SQL langsung. Kebutuhan perubahan dilaporkan
  sebagai proposal untuk FINISHING. Hanya penanggung jawab FINISHING yang telah
  ditetapkan dan setelah gate FINISHING dibuka boleh mengimplementasikan DB;
  Developer 4 tidak otomatis berwenang. Aturan ini berlaku penuh dan tidak
  memerlukan pembacaan dokumen lain di `task/`.
  Batas ini **tidak menghentikan task**: selesaikan seluruh bagian yang tidak
  memerlukan DB, catat proposalnya, dan lanjutkan.
- Jangan pernah menaruh secret, `.env`, service role key, atau token ke kode,
  fixture, log, dokumentasi, maupun aplikasi Flutter.
- Validasi authorization di backend; menyembunyikan kontrol UI bukan keamanan.
- Pertahankan pola dan library yang telah digunakan. Hindari duplikasi
  service/helper serta dependency baru untuk fungsi yang sudah ada.
- Perubahan di luar allow-list/file developer lain diperbolehkan bila benar-benar
  diperlukan untuk menyelesaikan tugas: lakukan perubahan **minimum**, jaga bentuk
  response/kontrak yang ada, jangan merusak pekerjaan developer lain, dan
  dokumentasikan file/alasan/dampak pada laporan. Jangan berhenti hanya karena
  file berada di area yang sebelumnya dikerjakan developer lain.
- Perubahan Flutter harus menjaga loading/error/empty state, navigasi, aksesibilitas,
  layout sempit/lebar dan gaya visual yang telah ada.
- Perubahan backend harus menjaga bentuk response dan middleware error yang ada;
  periksa authorization/ownership serta validasi masukan ketika relevan.
- Jangan menyalin konfigurasi SiagaBanjir yang khusus NestJS, MySQL, domain banjir,
  atau kebijakan branch/commit yang khusus repo tersebut.

## 7. Verifikasi bertingkat

Jalankan pemeriksaan tersempit yang membuktikan perubahan; naikkan cakupan hanya
bila dampaknya memang lebih luas atau hasilnya meragukan. Perintah targeted sudah
tersedia, sehingga suite penuh tidak perlu dijalankan untuk setiap perubahan kecil.

| Dampak perubahan | Perintah |
|---|---|
| Satu/beberapa file Dart | `cd apps; flutter analyze <path>` (mis. `flutter analyze lib/features/auth`) |
| Satu/beberapa file backend | `cd backend; node scripts/check-syntax.js <path>` |
| Format/JSON backend | `cd backend; node scripts/check-format.js <path>` |
| Skill, katalog, dokumen instruksi | `npm --prefix backend run validate:skills` |
| Docs/config saja | validator/format terkait; checks aplikasi dilewati dengan alasan |
| Lintas stack atau kelas L | `flutter analyze --no-fatal-infos` + `npm run check` + `npm run format:check` + `npm run validate:skills` |

- `npm run lint` adalah alias `npm run check`; jangan jalankan keduanya.
- Biaya nyata: `flutter analyze` ±8–10 detik **terlepas dari cakupan** (startup
  analyzer dominan), jadi targeted tidak menghemat waktu berarti — jalankan sekali
  setelah perubahan selesai, bukan setelah setiap edit. `node scripts/check-syntax.js <file>`
  ±0,2 detik vs ±5 detik untuk seluruh backend, sehingga cocok untuk iterasi cepat.
- Yang paling mahal adalah membaca dokumen/diff dan mencetak output panjang — hemat
  di situ, bukan dengan melewatkan check yang relevan.
- Sebelum push/PR, `.githooks/pre-push` dan CI menjalankan suite penuh; gate
  otoritatif tetap CI dan status `PR Quality Gate`.
- Catat hasil per check sebagai PASS/FAIL/BLOCKED/NOT RUN/SKIPPED, dan bedakan
  analisis statis, integrasi Supabase/API, serta validasi UI/perangkat.
- Bila check gagal, perbaiki akar masalahnya sendiri dan ulangi sampai selesai;
  jangan mengembalikan error yang masih dapat diperbaiki kepada pemilik proyek.
- Perbarui dokumentasi bila fakta atau cara kerja berubah. Jangan mengklaim
  provider eksternal, deployment, aksesibilitas penuh, atau keamanan penuh telah diuji.

## 8. Keamanan dan data

Gunakan `.env.example` sebagai daftar nama konfigurasi saja; jangan menampilkan
nilai `.env`. Jangan menjalankan mutasi database/provisioning akun sungguhan,
menghubungi provider berbayar, atau memakai data pribadi pada pengujian. Gunakan
fixtures sintetis dan environment uji bila tersedia.

## 9. Peta dokumen — baca bagian yang relevan

- [`PRD.md`](PRD.md) — 2 aktor/hak akses · 3 event & publikasi · 4 kategori tiket &
  form · 5 desain tiket · 6 dua link · 7 registrasi/order/peserta · 8 pembayaran ·
  9 QR & check-in · 11 UI/UX · 12 kontrak teknis · 13 aturan bisnis · 15 OPEN
  DECISION & TECHNICAL GAP.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Kondisi aktual · Alur kerja · UI
  quality · Batas integrasi & keamanan, dengan subbagian per area (login, navigasi,
  lifecycle event, integrasi Tahap 3, form peserta, email tiket, QR/check-in, PDF
  tiket, undangan staf). Cari heading area yang berubah.
- [`docs/DATABASE.md`](docs/DATABASE.md) — Status · Entitas & relasi · Keputusan
  constraint · Langkah aman sebelum migration. Schema aktual tetap
  `backend/prisma/schema.prisma`.
- [`docs/AI_WORKFLOW.md`](docs/AI_WORKFLOW.md) — susunan sistem kerja AI dan hasil
  pengukuran efisiensi (tanpa menambah aturan).

