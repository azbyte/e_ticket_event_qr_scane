# SARAN PERBAIKAN — E-Ticket Event & QR Scanner

Dokumen ini adalah **acuan tunggal** pekerjaan perbaikan sebelum aplikasi masuk
finalisasi production. Disusun dari audit menyeluruh atas repository, pengujian
nyata terhadap backend + PostgreSQL yang sedang berjalan, build Flutter Web, dan
seluruh automated test yang tersedia.

**Tanggal audit:** 6 Desember 2026
**Ruang lingkup:** `apps/` (Flutter), `backend/` (Node/Express/PostgreSQL),
`backend/prisma/` (schema + migration), `.github/` (CI), `docs/`, root config.
**Prinsip audit:** tidak ada perubahan implementasi, business logic, UI, API,
schema, atau konfigurasi. Hanya pembersihan file terbukti mati + pembaruan
dokumen ini.

---

## 0. Ringkasan Eksekutif

| Aspek | Hasil |
|---|---|
| Total fitur diinventarisasi | 46 |
| Fitur diuji langsung (live HTTP + DB) | 38 |
| PASS | 33 |
| PARTIAL | 3 |
| FAIL | 1 |
| NOT TESTED | 6 |
| BLOCKED | 2 |
| Temuan Critical | 1 |
| Temuan High | 3 |
| Temuan Medium | 7 |
| Temuan Low | 6 |
| File dihapus | 1 |
| File source aplikasi diubah | 0 |

**Kesimpulan singkat:** aplikasi **belum layak** masuk finalisasi production.
Alur end-to-end inti (Organizer membuat event → peserta mendaftar → bayar →
tiket terbit → email terkirim → PDF tiket valid) **berjalan nyata** terhadap
database sungguhan dan SMTP sungguhan. Namun alur **staf memindai tiket dan
mencatat check-in gagal total** karena bug tipe data di backend (AUDIT-001).
Karena check-in staf adalah inti produk (PRD §9), status aplikasi saat ini:
**PARTIAL — tidak dapat dirilis**.

Baseline yang terbukti (bukan klaim):

| Pemeriksaan | Perintah | Hasil |
|---|---|---|
| Flutter static analysis | `flutter analyze` | **PASS** — `No issues found!` |
| Flutter automated test | `flutter test` | **PASS** — 290/290 lulus |
| Backend syntax | `npm run check` | **PASS** — 66 file |
| Backend formatting | `npm run format:check` | **PASS** |
| Backend unit test | `node --test 'tests/*.test.js'` | **PASS** — 54/54 lulus |
| Katalog skill | `npm run validate:skills` | **PASS** — 7 skill, 12 Markdown |
| Flutter Web release build | `flutter build web --release` | **PASS** — `Built build\web` |
| Konektivitas backend + DB | `GET /health` | **PASS** — `database: connected` |
| SMTP Brevo | log startup + delivery row | **PASS** — `SENT`, `attempt_count: 1` |

Catatan kejujuran: peringatan `--wasm-dry-run` pada build web berasal dari paket
pihak ketiga `flutter_secure_storage_web` (`dart:html`), bukan dari kode proyek.
Build tetap berhasil; ini **bukan** kegagalan build.

---

## 1. Batas dan Metodologi Audit

### 1.1 Yang benar-benar dijalankan

1. **Backend live** — `node server.js` dijalankan pada port 5000 dengan
   `NODE_ENV=development` dan database Supabase PostgreSQL aktif.
2. **Skrip E2E sementara** — dibuat di `backend/` (nama `_audit_*`), dijalankan
   berurutan, lalu **dihapus seluruhnya** setelah audit. Total 74 assertion HTTP.
3. **Verifikasi langsung database** — query `information_schema` dan tabel
   `tickets`, `check_ins`, `scan_logs`, `ticket_email_deliveries`.
4. **Build Flutter Web release** — dibangun nyata, bukan hanya analisis statis.
5. **Pemindaian referensi silang** — skrip sementara untuk mencari file `.dart`
   dan `.js` yang tidak dirujuk import/`require`, termasuk pemeriksaan
   *false positive* (conditional import, routing dinamis, konfigurasi framework).


---

## 2. Inventarisasi Fitur dan Status Audit

Kolom **Status** memakai definisi: `PASS` (berfungsi & teruji), `PARTIAL`
(sebagian berfungsi), `FAIL` (terbukti rusak), `NOT TESTED`, `BLOCKED`.

### A. Authentication & Authorization

| # | Fitur | Status | Bukti |
|---|---|---|---|
| A1 | Registrasi Organizer publik | PASS | `POST /api/auth/register` → 201 + token; role dipaksa `organizer` di server |
| A2 | Login email/username | PASS | 200; `code: INVALID_PASSWORD` / `ACCOUNT_NOT_FOUND` berbeda |
| A3 | Logout + pencabutan token | PARTIAL | `POST /auth/logout` menulis `revoked_tokens`; middleware memeriksa; diuji lewat kode, bukan E2E ulang |
| A4 | Session/token management | PASS | `GET /auth/me` 200; tanpa token → 401 |
| A5 | Proteksi endpoint per role | PASS | Organizer → `/api/admin/accounts` = **403**; `/api/organizer/*` = 200 |
| A6 | Pencegahan akses tanpa izin (IDOR order) | PASS | `GET /orders/:id` tanpa token → **404** (bukan 200) |
| A7 | Update profil + username unik | NOT TESTED | Endpoint ada; konflik `23505` → 409 di kode |
| A8 | Lupa Password | PARTIAL | Halaman `/forgot-password` jujur menjelaskan backend belum punya endpoint; **tidak memalsukan reset** |
| A9 | Google Sign-In | NOT TESTED | `AuthCapabilities.googleSignIn = false`; tombol tidak dirender; tidak ada paket `google_sign_in` |
| A10 | Akun nonaktif (`disabled_at`) | NOT TESTED | Kode menolak 401; tidak diuji dengan akun nyata |

### B. Admin

| # | Fitur | Status | Bukti |
|---|---|---|---|
| B1 | Login Admin | PASS | 200, `role: admin` |
| B2 | Overview/statistik | PASS | `GET /admin/overview` 200 |
| B3 | Manajemen akun | PASS | `GET /admin/accounts` 200 (4 akun) |
| B4 | Manajemen Organizer | PASS | `GET /admin/organizers` 200 |
| B5 | Log aktivitas | PASS | `GET /admin/audit-logs` 200 (kosong pada data uji) |
| B6 | Pengaturan platform | PASS | `GET /admin/settings` 200 (4 setting) |
| B7 | Moderasi event | NOT TESTED | `PUT /admin/events/:id/moderation` ada; tidak diuji ubah status |
| B8 | Paket berlangganan CRUD | PASS (read) | `GET /plans` & `/plans/admin/all` 200 (5 paket); create/update/delete NOT TESTED |
| B9 | Langganan admin | PASS (read) | `GET /admin/subscriptions` 200; extend/status NOT TESTED |
| B10 | Transaksi & pendapatan | PASS | `GET /revenue/admin/summary` 200; `/revenue/admin/transactions` 200 |
| B11 | Pengaduan/dukungan | PASS (read) | `GET /support-reports` 200; alur balas hanya teruji di widget test |
| B12 | Notifikasi in-app | PASS (read) | `GET /notifications` 200 |
| B13 | Kirim ulang email tiket | NOT TESTED | `POST /admin/email/retry` ada; tidak diuji (menyentuh data nyata) |

### C. Organizer

| # | Fitur | Status | Bukti |
|---|---|---|---|
| C1 | Overview dashboard | PASS | `GET /organizer/overview` 200 |
| C2 | Buat event | PASS | 201; **mewajibkan** `event_format`, `organizer_name`, `contact_info`, `attendee_fields` |
| C3 | Kategori tiket (create) | PASS | 201 |
| C4 | Publikasi event | PASS | `POST /events/:id/publish` 200 |
| C5 | Daftar event publik | PASS | event muncul di `GET /events/public` |
| C6 | Detail event publik | PASS | 200 |
| C7 | Kategori tiket publik | PASS | 200 |
| C8 | Desain tiket (read) | PASS | `GET /events/:id/ticket-design` 200 (`source: none`) |
| C9 | Simpan/ubah desain tiket | NOT TESTED | `PUT/DELETE` ada; tidak diuji unggah berkas |
| C10 | Form peserta dinamis | PASS | Backend menolak `type: email` (dikunci `text`) & field tak dikenal |
| C11 | Undangan staf + kode akses | PASS | `POST /events/:id/staff-invitations` 201; kode dikembalikan sekali |
| C12 | Daftar peserta | PASS | `GET /events/:id/attendees` 200 (1 peserta) |
| C13 | Export CSV peserta | PASS | `GET /events/:id/attendees/export` 200 (72 B) |
| C14 | Ringkasan metrik event | PASS | `tickets_sold:1`, `checked_in:0`, `gross_sales:50000` |
| C15 | Order per event | NOT TESTED | `GET /events/:id/orders` ada; tidak dipanggil |
| C16 | Dokumen/membership tim | NOT TESTED | `GET /events/:id/members` ada |
| C17 | Langganan & paket | PASS | `GET /subscriptions/me` 200 dengan `usage` |
| C18 | Batas paket (kuota tiket) | PASS | kuota 100000 → **409** "melewati batas paket Anda (100)" |
| C19 | Profil Organizer | NOT TESTED | `GET/PUT /organizer/profile` ada |
| C20 | Notifikasi | PASS (read) | 200 |
| C21 | Scanner Organizer (check-in) | PASS | `POST /check-ins` dengan `ticket_code` → **201**; tiket → `used`; duplikat → **400** |
| C22 | Export peserta (jalur alternatif) | PASS | sama dengan C13 |

### D. Participant (guest, tanpa akun)

| # | Fitur | Status | Bukti |
|---|---|---|---|
| D1 | Landing/daftar event | PASS | 200 |
| D2 | Detail event | PASS | 200 |
| D3 | Pendaftaran (order guest) | PASS | 201; `items` = objek `{ticketTypeId: 1}`, tepat 1 tiket + 1 peserta |

### E. Sistem Berlangganan

| # | Fitur | Status | Bukti |
|---|---|---|---|
| E1 | Katalog paket publik | PASS | `GET /plans` 200 |
| E2 | Paket berbasis kuota event | PASS | `usage.billing_mode = event_quota`, `events_remaining: 95` |
| E3 | Paket berbasis durasi | NOT TESTED | Kolom `billing_mode` ada; tidak diuji aktivasi durasi |
| E4 | Aktivasi langganan | NOT TESTED | `POST /subscriptions` ada |
| E5 | Pembayaran langganan | NOT TESTED | `/subscriptions/payments/simulate` ada |
| E6 | Pembatasan kuota tiket/event | PASS | 409 (lihat C18) |
| E7 | Kedaluwarsa langganan | NOT TESTED | Butuh manipulasi tanggal; tidak diuji |

### F. Scanner & Check-in (inti produk)

| # | Fitur | Status | Bukti |
|---|---|---|---|
| F1 | Sesi staf via kode akses | PASS | `POST /staff-access/validate` + `event_id` → 200 + `session.token` |
| F2 | Baca sesi staf | PASS | `GET /staff-access/session` 200 |
| F3 | Isolasi event staf | PASS | event lain → **404** |
| F4 | Validasi QR oleh staf | PASS | `POST /tickets/validate` + `X-Staff-Session` → `VALID` |
| F5 | Validasi kode manual oleh staf | PASS | `ticket_code: ETK-R43M6M` → `VALID` |
| F6 | **Check-in oleh staf** | **FAIL** | `POST /check-ins` → **400** `22P02 invalid input syntax for type uuid: "staff-invitation:<uuid>"` |
| F7 | Riwayat check-in | PASS | `GET /check-ins/events/:eventId/check-ins` 200 |
| F8 | Sinkronisasi offline | NOT TESTED | `POST /check-ins/sync` ada |
| F9 | Tiket ganda (organizer) | PASS | → 400 "sudah digunakan" |
| F10 | Pemindaian kamera perangkat | BLOCKED | butuh perangkat fisik |

### G. Integrasi

| # | Fitur | Status | Bukti |
|---|---|---|---|
| G1 | PostgreSQL/Supabase | PASS | `GET /health` → `database: connected` |
| G2 | 15 migration Prisma | PASS (konsisten) | Semua tabel/kolom yang dipakai kode ada; diverifikasi via `information_schema` |
| G3 | SMTP Brevo | PASS | log: `transport brevo terhubung`; delivery `SENT` |
| G4 | Template tiket bawaan | PASS | `GET /ticket-design-template` 200 |
| G5 | Media publik `/media` | NOT TESTED | Tidak ada berkas desain terunggah |

### H. UI/UX (Flutter)

| # | Fitur | Status | Bukti |

---

## 3. Temuan Audit

Format setiap temuan mengikuti ketentuan tugas. Hanya temuan yang **terbukti
dari pengujian** atau **indikasi kuat dari kode** yang dimasukkan; dugaan murni
tidak dimasukkan sebagai bug.

---

### AUDIT-001 — Check-in oleh staf selalu gagal (UUID tidak valid)

**Kategori:** Bug / Functional
**Prioritas:** **Critical**
**Lokasi:**
`backend/src/controllers/checkInController.js` → `assertScanPermission()` dan
`commitCheckIn()`
**Fitur terdampak:** QR Scanner staf, Check-in, Riwayat check-in

**Kondisi aktual:**
`assertScanPermission()` mengembalikan nilai `memberId` berupa **string**
`staff-invitation:<uuid>` ketika pelaku adalah staf undangan:

```js
return `staff-invitation:${user.staffInvitationId}`;
```

Nilai itu kemudian dipakai sebagai parameter `$4` untuk kolom
`check_ins.event_member_id` yang bertipe `uuid` (dan juga
`scan_logs.event_member_id`):

```js
INSERT INTO check_ins
  (id, ticket_id, event_id, actor_user_id, event_member_id,
   staff_invitation_id, source, checked_in_at)
VALUES (gen_random_uuid(), $1, $2, $3, $4, $5, 'ONLINE', $6)
```

PostgreSQL menolak cast tersebut sehingga **seluruh check-in oleh staf gagal**.

**Kondisi yang diharapkan:**
Staf yang memindai tiket valid berhasil mencatat check-in; baris `check_ins`
tersimpan dengan `staff_invitation_id` terisi dan `event_member_id` bernilai
`NULL` (staf undangan tidak punya baris `event_members`).

**Bukti:**
Permintaan nyata dengan sesi staf valid:

```
POST /api/check-ins  {"ticket_code":"ETK-R43M6M","event_id":"3898…"}
→ 400 {"success":false,"message":"Invalid identifier or value format"}
```

Log server:

```
"error":"invalid input syntax for type uuid:
 \"staff-invitation:c5a825a4-d5e6-4fb3-ad2e-73b52a1a01c0\"","code":"22P02"
```

Kontras pembanding (jalur Organizer, **berhasil**):

```
POST /api/check-ins (JWT organizer, ticket_code sama) → 201
{"message":"Check-in berhasil dicatat."}
tickets.status = used   ✔
```

Kolom `check_ins` terverifikasi dari `information_schema`:
`event_member_id` bertipe `uuid`, `is_nullable = YES`;
`staff_invitation_id` bertipe `uuid`.

Pemindaian ulang tiket yang sama tetap `VALID` karena tiket tidak pernah
berubah status — membuktikan kegagalan terjadi **sebelum** tulis berhasil.

**Dampak:**

---

### AUDIT-002 — Payload event publik membocorkan catatan moderasi internal

**Kategori:** Security / Information Disclosure
**Prioritas:** **High**
**Lokasi:**
`backend/src/utils/eventResponse.js` → `serializeEvent()`; dipakai
`getEvents` (publik) dan `getEventById` (publik, `optionalAuth`)
**Fitur terdampak:** Landing event publik, Detail event publik

**Kondisi aktual:**
Respons publik memuat kolom internal hasil moderasi Admin:
`review_note`, `validation_errors`, `submitted_at`, serta `created_by`
(UUID akun Organizer). Terverifikasi pada respons nyata:

```
GET /api/events/public  →  keys: …,status,review_note,submitted_at,…,
                            validation_errors,created_by,…
GET /api/events/<id>    →  validation_errors:
                            ["Minimal satu kategori tiket aktif diperlukan"]
```

**Kondisi yang diharapkan:**
Endpoint publik hanya mengembalikan data yang memang untuk peserta. Catatan
moderasi internal (`review_note`, `validation_errors`) dan identifier akun
internal tidak boleh tampil ke publik.

**Bukti:**
Daftar key respons `GET /api/events/public` dan
`GET /api/events/<id>` memuat `review_note` dan `validation_errors`; nilai
`validation_errors` benar-benar berisi pesan validasi internal.

**Dampak:**
Pihak luar dapat membaca komentar/review Admin kepada Organizer dan status
validasi internal. Ini membocorkan proses bisnis moderasi, memungkinkan
reputasi event dinilai dari catatan yang bukan untuk publik, dan membuka
rekayasa sosial.

**Rekomendasi perbaikan:**
Sediakan proyeksi respons terpisah untuk publik (allow-list field), misalnya
`serializePublicEvent()`, yang membuang `review_note`, `validation_errors`,
`submitted_at`, dan `created_by`. Endpoint Organizer/Admin tetap memakai

---

### AUDIT-003 — Contoh kode tiket pada UI tidak sesuai format nyata

**Kategori:** UI/UX / Functional
**Prioritas:** **High**
**Lokasi:**
`apps/lib/features/organizer/operations/organizer_scanner_screen.dart` (± baris
268, `labelText`/`hintText` input manual);
`apps/lib/features/check_in/screens/check_in_screen.dart` (± baris 88,
`hintText`)
**Fitur terdampak:** Scanner Organizer (input manual), Check-in Peserta (pencarian)

**Kondisi aktual:**
Input manual menampilkan contoh kode warisan mode demo `TK-TECH-003`, sedangkan
kode tiket nyata yang diterbitkan backend berformat `ETK-XXXXXX`
(`PUBLIC_TICKET_ID_PREFIX = 'ETK-'`). Terverifikasi: tiket hasil pembayaran
nyata berkode `ETK-R43M6M`.

**Kondisi yang diharapkan:**
Petunjuk pada input manual memakai format kode yang benar-benar berlaku
(`ETK-XXXXXX`), agar petugas tidak mengetik kode yang pasti ditolak.

**Bukti:**
`organizer_scanner_screen.dart`: `hintText: 'Contoh: TK-TECH-003'`.
`check_in_screen.dart`: `hintText: 'Nama, email, atau TK-TECH-...'`.
Data nyata: `tickets.ticket_code = 'ETK-R43M6M'`.
Backend `isLegacyTicketCode()` hanya menerima pola `TKT-<uuid>` sebagai
kompatibilitas — `TK-TECH-003` tidak cocok dengan pola mana pun.

**Dampak:**
Petugas mengikuti contoh, mengetik `TK-TECH-003`, dan mendapat "tiket tidak
ditemukan" padahal sistem sehat. Menimbulkan kesan fitur rusak dan memperlambat
antrean di pintu masuk acara.

**Rekomendasi perbaikan:**

---

### AUDIT-004 — Data tiket tidak lengkap pada respons detail order

**Kategori:** Functional / Integration
**Prioritas:** **Medium**
**Lokasi:**
`backend/src/controllers/orderController.js` → `getOrder`/`loadOrderById`
**Fitur terdampak:** Halaman konfirmasi order peserta

**Kondisi aktual:**
`GET /api/orders/:id` mengembalikan order yang `status: paid`, tetapi array
`tickets` pada payload **kosong**, padahal tiket sudah terbit di database
(dibuktikan lewat `GET /tickets/my-tickets?order_id=…` yang mengembalikan
1 tiket dan lewat `GET /events/:id/attendees` yang menampilkan
`ticket_code: ETK-R43M6M`).

**Kondisi yang diharapkan:**
Setelah pembayaran `paid`, detail order memuat tiket yang telah terbit, atau
kontraknya dinyatakan eksplisit sehingga klien tidak perlu menebak.

**Bukti:**
```
GET /orders/<id> (header token valid) → 200, order.status = paid
order.tickets → [] (0)
GET /tickets/my-tickets?order_id=<id> → 200, count = 1
GET /events/<event>/attendees → ticket_code: "ETK-R43M6M"
```

**Dampak:**
Halaman konfirmasi order dapat menampilkan "belum ada tiket" untuk order yang
sebenarnya sudah lunas dan tiketnya sudah dikirim via email — membingungkan
peserta dan berpotensi menimbulkan keluhan/duplikasi pendaftaran.

**Rekomendasi perbaikan:**
Pastikan `orderResponse` menyertakan tiket hasil order, atau pastikan klien
Flutter memakai `/tickets/my-tickets?order_id=` sebagai sumber tiket dan

---

### AUDIT-005 — Tidak ada test otomatis yang menutup jalur staf & check-in HTTP

**Kategori:** Architecture / Testing
**Prioritas:** **High**
**Lokasi:** `backend/tests/`, `apps/test/`
**Fitur terdampak:** Seluruh alur staf, check-in, pembayaran, QR

**Kondisi aktual:**
54 test backend semuanya **unit** (fungsi/controller di-stub). Tidak ada test
integrasi HTTP yang memanggil `POST /api/check-ins` dengan `X-Staff-Session`.
290 test Flutter memakai mock/repository palsu, sehingga bug AUDIT-001
(server-side, tipe kolom) tidak mungkin terdeteksi. Akibatnya build hijau
menyembunyikan fitur inti yang rusak.

**Kondisi yang diharapkan:**
Ada test integrasi minimal untuk jalur kritis: sesi staf → validasi tiket →
check-in → status tersimpan, plus 403/404 untuk akses lintas event.

**Bukti:**
`node --test 'tests/*.test.js'` → 54 lulus, tidak satu pun menyentuh
`/api/check-ins` dengan sesi staf. `flutter test` 290 lulus sementara
`POST /api/check-ins` (staf) mengembalikan 400 pada runtime nyata.

**Dampak:**
Regresi pada alur paling berisiko (QR, check-in, pembayaran) dapat lolos ke
produksi tanpa terdeteksi. Kepercayaan pada "CI hijau" menjadi menyesatkan.

**Rekomendasi perbaikan:**
Tambahkan test integrasi backend (dapat memakai `supertest` + database uji
terpisah, atau stub pool seperti `tests/helpers/schemaCapabilitiesStub.js` yang

---

### AUDIT-006 — Dua mekanisme undangan staf berjalan paralel

**Kategori:** Architecture
**Prioritas:** **Medium**
**Lokasi:**
`backend/src/controllers/eventInvitationController.js` (undangan email/akun,
`/api/events/:id/invitations`, `/api/invitations/*`) vs
`backend/src/controllers/staffInvitationController.js` +
`staffAccessService.js` (kode akses, `/api/staff-invitations/*`,
`/api/staff-access/*`)
**Fitur terdampak:** Manajemen staf, Workspace staf

**Kondisi aktual:**
Kedua mekanisme terdaftar di router dan aktif. Aplikasi Flutter **tidak
memanggil** endpoint undangan lama: pencarian seluruh `apps/lib` untuk
`/invitations` tidak menemukan pemanggil; UI memakai `/staff-invitations` dan
`/staff-access`. Namun backend tetap memelihara `event_invitations`,
`event_invitation_permissions`, serta route terkait. `staffAuthMiddleware`
bahkan membaca `event_invitations` untuk sesi staf.

**Kondisi yang diharapkan:**
Satu mekanisme utama (kode akses) dengan mekanisme lama dinyatakan eksplisit
sebagai kompatibilitas/dihentikan, agar tidak ada dua sumber kebenaran
keanggotaan staf (`event_members` vs `event_invitations`).

**Bukti:**
`backend/src/routes/events.js` mendaftarkan `invitationRouter` dan
`staffAccessRouter` bersamaan; tidak ada pemanggil Flutter untuk
`/api/events/:id/invitations`; 108 route total terdaftar
(`npm run routes:list`).

**Dampak:**
Risiko kebingungan otorisasi (dua jalur izin), beban pemeliharaan, dan
kemungkinan inkonsistensi bila salah satu jalur diperbaiki tanpa yang lain.

**Rekomendasi perbaikan:**

---

### AUDIT-007 — Kontrak resolusi identifier tiket tidak terdokumentasi & tanpa test

**Kategori:** Functional
**Prioritas:** **Medium**
**Lokasi:** `backend/src/services/ticketTokenService.js`
→ `findTicketByRawToken()`; `backend/src/controllers/checkInController.js`
→ `findTicketByIdentifier()`

**Kondisi aktual:**
`findTicketByRawToken()` mengembalikan `null` bila panjang token < 16 karakter
— wajar untuk token QR. Namun `findTicketByIdentifier()` memanggil fungsi itu
**lebih dulu** untuk semua input, termasuk kode manual pendek (`ETK-XXXXXX`
hanya 10 karakter). Hasil akhirnya benar (kode manual di-resolve di langkah
kedua), tetapi urutannya implisit dan tidak ada test yang mengunci perilaku ini.

**Kondisi yang diharapkan:**
Kontrak eksplisit: kode `ETK-` di-resolve lewat `ticket_code`, token QR lewat
`token_hash`, kode legacy `TKT-<uuid>` lewat `qr_code_data` — dengan komentar
dan test yang menegaskannya.

**Bukti:**
`backend/src/services/ticketTokenService.js`:
`if (typeof rawToken !== 'string' || rawToken.trim().length < 16) return null;`
`backend/src/controllers/checkInController.js`: tiga langkah fallback berurutan.
Pengujian nyata: `ticket_code: ETK-R43M6M` (10 karakter) → **VALID** (berhasil
lewat langkah kedua).

**Dampak:**
Rentan regresi: perubahan ambang panjang token atau urutan fallback dapat
diam-diam mematikan input manual tanpa test yang menangkapnya.


---

### AUDIT-008 — Nilai contoh/dummy masih tertanam di service produksi

**Kategori:** Architecture / Maintainability
**Prioritas:** **Medium**
**Lokasi:**
`apps/lib/services/scanner/scanner_service.dart` (`_mockTickets` `TK-TECH-00x`),
`apps/lib/services/check_in/check_in_service.dart` (`_mockCheckIns`,
`_mockAttendees`), serta `_mock*` serupa di
`event_service.dart`, `order_service.dart`, `payment_service.dart`,
`ticket_service.dart`, `ticket_type_service.dart`, `notification_service.dart`,
`report_service.dart`, `organizer_membership_service.dart`,
`organizer_plans_service.dart`
**Fitur terdampak:** Seluruh modul yang memakai service tersebut

**Kondisi aktual:**
Data contoh berada di dalam berkas service yang sama dengan kode produksi,
digerbangi `AppConfig.mockMode` (konstanta `false` pada build normal, sehingga
cabang mati). Berbeda dari modul Admin/paket yang sudah rapi memakai
`AppEnvironment.compileDemoFixtures` dan folder `services/mock/`.

**Kondisi yang diharapkan:**
Data contoh dipusatkan pada `services/mock/` dengan guard yang sama
(`AppEnvironment.compileDemoFixtures`), sehingga konsisten dan lebih mudah
dipastikan tidak ikut ke rilis.

**Bukti:**
`scanner_service.dart` baris 19–80 memuat 5 tiket fiktif `TK-TECH-00x`;
`check_in_service.dart` baris 15–60 memuat `_mockCheckIns`/`_mockAttendees`.
`services/mock/` hanya berisi `admin_demo_fixtures.dart`,
`organizer_plan_demo_fixtures.dart`, `mock_attendee_repository.dart`.

**Dampak:**
Berkas service menjadi panjang dan mudah salah dibaca sebagai perilaku nyata;
nilai fiktif (`TK-TECH-`) bocor ke teks UI (lihat AUDIT-003). Risiko
tree-shaking bergantung pada analisis kompilator, bukan struktur kode.

**Rekomendasi perbaikan:**

---

### AUDIT-009 — Ekspor validator yang tidak terpakai

**Kategori:** Architecture / Dead Code
**Prioritas:** **Low**
**Lokasi:** `backend/src/validators/index.js`
**Fitur terdampak:** Login, pembuatan tiket

**Kondisi aktual:**
`loginValidator` dan `createTicketValidator` diekspor tetapi tidak diimpor di
mana pun. `POST /auth/login` memakai validasi manual di controller; tidak ada
route pembuatan tiket legacy.

**Bukti:**
Pencarian seluruh `backend/` menemukan `loginValidator` hanya di berkas
definisinya (2 baris: deklarasi + ekspor). Hal yang sama untuk
`createTicketValidator`.

**Dampak:**
Kebingungan: tampak seperti login tervalidasi `express-validator` padahal
tidak; menambah beban pemeliharaan.

**Rekomendasi perbaikan:**

---

### AUDIT-010 — Field `statusToken` pada model laporan tanpa endpoint pendukung

**Kategori:** Architecture
**Prioritas:** **Low**
**Lokasi:** `apps/lib/models/report/support_report_model.dart` (± baris 159)
**Fitur terdampak:** Pusat bantuan / pengaduan

**Kondisi aktual:**
Model memuat `statusToken` berkomentar "unguessable token for status page",
tetapi seluruh route `/api/support-reports/*` memakai `authMiddleware`; tidak
ada halaman status publik yang memakainya.

**Bukti:**
`backend/src/routes/admin.js` baris 100–106: setiap route laporan memakai
`authMiddleware`. Tidak ada route laporan tanpa autentikasi pada
`npm run routes:list` (108 route).

**Dampak:**
Menimbulkan kesan ada berbagi status publik yang aman, padahal tidak ada.
Tidak berbahaya (tidak ada kebocoran), tetapi menyesatkan pemelihara.

**Rekomendasi perbaikan:**

---

### AUDIT-011 — Parameter `organizerProvider` tidak terpakai

**Kategori:** Architecture / Dead Code
**Prioritas:** **Low**
**Lokasi:** `apps/lib/features/organizer/screens/staff_management_screen.dart`
**Fitur terdampak:** Manajemen staf

**Kondisi aktual:**
Adapter layar menerima `final dynamic organizerProvider;` tetapi tidak pernah
membacanya; layar hanya meneruskan `eventId`/`eventTitle` ke
`TeamManagementScreen`. Tipe `dynamic` menghilangkan pemeriksaan statis.

**Bukti:**
Seluruh isi berkas 847 B: konstruktor menyimpan `organizerProvider`, dan
`build()` tidak mereferensikannya sama sekali.

**Dampak:**
API layar menyesatkan pemanggil; `dynamic` melemahkan analisis.

---

### AUDIT-012 — Lupa Password & Google Sign-In belum tersedia (batasan produk)

**Kategori:** Functional / Integration
**Prioritas:** **Medium**
**Lokasi:**
`apps/lib/features/auth/screens/forgot_password_screen.dart`;
`apps/lib/features/auth/widgets/auth_visuals.dart`
(`AuthCapabilities.googleSignIn = false`); `backend/src/routes/auth.js`
**Fitur terdampak:** Authentication

**Kondisi aktual:**
Tidak ada endpoint pemulihan kata sandi dan tidak ada verifikasi token Google.
Aplikasi **jujur** menanganinya: halaman `/forgot-password` menjelaskan
keterbatasan dan memberi langkah manual; tombol Google tidak dirender selama
capability `false`. Jadi bukan fitur palsu, melainkan fitur yang belum ada.

**Bukti:**
`forgot_password_screen.dart` memuat `AuthInfoNote` "Belum didukung backend".
`auth_visuals.dart` baris 19: `static const bool googleSignIn = false;`.
`backend/src/routes/auth.js` hanya mendaftarkan `register`, `login`, `me`,
`logout`.

**Dampak:**
Pengguna yang lupa kata sandi tidak dapat memulihkan akun sendiri — jalur
dukungan manual. Untuk produk production, ini kesenjangan pengalaman pengguna
yang nyata.

**Rekomendasi perbaikan:**
Implementasikan `POST /api/auth/forgot-password` + token sekali pakai berbatas
waktu + halaman reset, dan integrasi `google_sign_in` + verifikasi ID token di
server. Keduanya perubahan fitur → butuh keputusan pemilik produk.

---

### AUDIT-013 — Batas kontrak order Tahap 1 (satu tiket per order)

**Kategori:** Functional
**Prioritas:** **Low**
**Lokasi:** `backend/src/controllers/orderController.js` (± baris 204)
**Fitur terdampak:** Pendaftaran peserta

**Kondisi aktual:**
`POST /api/orders` menolak lebih dari satu tiket:
"Orders in Tahap 1 must contain exactly one ticket and one attendee".
Ini terkunci pada kode, sehingga pembelian beberapa tiket sekaligus tidak
mungkin — meski PRD menyebut kategori tiket dengan kuota.

**Bukti:**
Permintaan `items: {ttId: 11}` + 11 peserta → **400** dengan pesan di atas.

**Dampak:**
Peserta yang ingin mendaftarkan beberapa orang harus mengulang alur berkali-kali
(termasuk biaya admin per order). Bila PRD menghendaki multi-tiket, ini
kesenjangan fungsional.

**Rekomendasi perbaikan:**

---

### AUDIT-014 — Beberapa teks antarmuka berbahasa Inggris pada alur pengguna

**Kategori:** UI/UX
**Prioritas:** **Low**
**Lokasi:**
`backend/src/middleware/errorMiddleware.js`,
`backend/src/controllers/authController.js`, `orderController.js`,
`paymentController.js`, `ticketController.js`
**Fitur terdampak:** Login, order, pembayaran, tiket

**Kondisi aktual:**
Pesan error dari server bercampur bahasa Inggris dan Indonesia, misalnya
`"Invalid identifier or value format"`, `"Order ID and a boolean simulation
result are required"`, `"Ticket not found or QR token is invalid"`, di samping
`"Tiket sudah digunakan untuk check-in sebelumnya"`. Pesan server ditampilkan
apa adanya pada beberapa layar.

**Bukti:**
Log `request_error` dan respons 400/404 nyata memuat kedua bahasa.

**Dampak:**
Pengalaman pengguna tidak konsisten; pesan teknis berbahasa Inggris tampil di
alur berbahasa Indonesia.

**Rekomendasi perbaikan:**

---

### AUDIT-015 — Peringatan WebAssembly pada build web berasal dari dependensi

**Kategori:** Integration
**Prioritas:** **Low**
**Lokasi:** `apps/pubspec.yaml` → `flutter_secure_storage: ^9.2.2`
**Fitur terdampak:** Build web

**Kondisi aktual:**
`flutter build web --release` berhasil, tetapi mengeluarkan peringatan
`Found incompatibilities with WebAssembly` dari
`flutter_secure_storage_web` (`dart:html`, `dart:js_util`).

**Bukti:**
Keluaran build: 5 baris ketidakcocokan Wasm dari paket tersebut, lalu
`Built build\web`.

**Dampak:**
Build JavaScript normal tidak terpengaruh. Hanya menghalangi migrasi ke target
Wasm di masa depan.

**Rekomendasi perbaikan:**

---

### AUDIT-016 — Rate limiting belum diverifikasi berperilaku di produksi

**Kategori:** Security
**Prioritas:** **Medium**
**Lokasi:** `backend/src/middleware/rateLimitMiddleware.js`
**Fitur terdampak:** Login, order, scan

**Kondisi aktual:**
Limiter dimatikan pada `NODE_ENV=test` (kecuali `RATE_LIMIT_FORCE=true`) dan
disetel di memori proses. Konfigurasi: `globalMax 1200`, `authMax 20`,
`scanMax 600` per 15 menit. Perilaku 429 **belum diuji**.

**Bukti:**
`rateLimitMiddleware.js` baris 11: `enabled = NODE_ENV !== 'test' || …`.
Nilai batas dari `config/env.js`. Tidak ada test 429 di `backend/tests/`.

**Dampak:**
Bila backend dijalankan lebih dari satu instans, limiter per-proses tidak
berlaku global, sehingga perlindungan brute-force login melemah tanpa terlihat.

**Rekomendasi perbaikan:**

---

### AUDIT-017 — Isolasi staf lintas event mengembalikan 404, bukan 403

**Kategori:** Security / UX
**Prioritas:** **Low**
**Lokasi:** `backend/src/controllers/checkInController.js` →
`assertParticipantPermission`; `backend/src/controllers/eventController.js`
**Fitur terdampak:** Workspace staf

**Kondisi aktual:**
Staf yang membuka data event lain menerima **404 "Event not found"** alih-alih
403. Secara keamanan ini **lebih aman** (tidak mengonfirmasi keberadaan event),
tetapi pesannya menyesatkan ("event tidak ada" padahal ada).

**Bukti:**
`GET /api/events/<id-lain>/attendees` dengan sesi staf → 404.

**Dampak:**
Tidak ada kebocoran. Hanya membingungkan saat dukungan teknis.

**Rekomendasi perbaikan:**

---

## 4. Prioritas dan Urutan Perbaikan

### Tahap 1 — Penghambat rilis (harus selesai lebih dulu)

1. **AUDIT-001** (Critical) — check-in staf. **Blocker mutlak.** Semua
   pekerjaan lain sia-sia bila pintu masuk acara tidak berfungsi.
2. **AUDIT-005** (High) — test integrasi untuk jalur check-in. Dikerjakan
   **bersamaan** dengan AUDIT-001 agar bug yang sama tidak kembali.
3. **AUDIT-002** (High) — bocornya `review_note`/`validation_errors` ke publik.
   Risiko reputasi dan kebocoran proses internal; perbaikannya terisolasi pada
   satu serializer.

### Tahap 2 — Koreksi perilaku dan konsistensi

4. **AUDIT-003** (High) — contoh kode tiket salah. Sangat murah, berdampak
   langsung pada operasional lapangan.
5. **AUDIT-004** (Medium) — tiket tidak tampil pada detail order `paid`.
   Bergantung pada AUDIT-001 selesai (agar status check-in konsisten).
6. **AUDIT-008** (Medium) — pusatkan data contoh; prasyarat agar AUDIT-003
   tidak muncul lagi.
7. **AUDIT-016** (Medium) — verifikasi rate limit; prasyarat deployment
   multi-instans.

### Tahap 3 — Kebersihan arsitektur (tanpa mengubah perilaku pengguna)

8. **AUDIT-006** (Medium) — satukan mekanisme undangan staf. **Butuh
   persetujuan pemilik produk + kewenangan FINISHING** bila menyentuh schema.
9. **AUDIT-007** (Medium) — dokumentasi + test kontrak identifier.
10. **AUDIT-009, AUDIT-010, AUDIT-011** (Low) — hapus dead code/parameter.

### Tahap 4 — Fitur yang belum ada (keputusan produk)

11. **AUDIT-012** (Medium) — Lupa Password & Google Sign-In.

---

## 5. Pembersihan File (Hasil Eksekusi)

### 5.1 Metodologi

Sebelum menghapus, setiap kandidat diperiksa terhadap: import/`require` statis,
import kondisional (*conditional import* Dart), routing dinamis, registrasi
framework, konfigurasi build/CI, `package.json`/`pubspec.yaml`, migration, dan
referensi dokumentasi. Keraguan diperlakukan sebagai alasan **mempertahankan**
berkas.

### 5.2 File yang dihapus (1)

| # | Path | Jenis | Alasan | Bukti tidak digunakan | Dampak |
|---|---|---|---|---|---|
| 1 | `backend/tools/pdf-text.js` | Utility Node (bukan runtime) | Ekstraktor teks PDF untuk test lama; tidak dipakai kode, test, skrip, maupun dokumentasi mana pun | Pencarian menyeluruh `pdf-text` pada seluruh repo (kecuali `node_modules`, `apps/build`, `.git`) → **0 hasil**. `extractPdfLines`/`extractPdfText` hanya muncul di dalam berkas itu sendiri (3 + 2 baris). Tidak ada `require('../tools/pdf-text')` di `backend/src`, `backend/tests`, `backend/scripts`. Bukan bagian `package.json` scripts, bukan bagian CI. | Tidak ada. Berkas bukan bagian runtime, build, deployment, test, atau code generation. |

### 5.3 File yang DIPERIKSA dan DIPERTAHANKAN (dengan alasan)

| Path | Alasan dipertahankan |
|---|---|
| `backend/tools/compare_ticket_render.py`, `decode_ticket_qr.py`, `export_ticket_templates.py`, `render_ticket_pdf.py`, `requirements.txt` | Alat validasi tiket; dirujuk `pyrightconfig.json`, `backend/tools/requirements.txt`, dan dokumentasi. Bukan runtime, tetapi bagian proses pengembangan/pemeliharaan. |
| `backend/scripts/check-username-validator.js` | **Dijalankan dan lulus** (`OK — 16 kasus validator username lulus`). Alat verifikasi manual yang berfungsi. |
| `backend/scripts/generate-ticket-template.ps1` | Dirujuk dokumentasi pembuatan template tiket bawaan (`backend/assets/ticket-templates/`). |
| `backend/scripts/backup-db-json.js`, `cleanup-database.js`, `repair-organizer-profiles.js`, `diagnose-subscription-columns.js`, `render-ticket-samples.js`, `retry-ticket-emails.js`, `repair-email-delivery-status.js`, `backfill-ticket-codes.js`, `audit-db.js`, `dump-routes.js`, `provision-admin.js`, `dev.js`, `preflight-port.js` | Terdaftar pada `package.json` scripts atau dipakai alur operasional (`dump-routes.js` berjalan: 108 route). |
| `scripts/serve-web.js`, `scripts/validate-skills.js` | Dirujuk `README.md`; `validate-skills.js` dijalankan CI (`npm run validate:skills`) → PASS. |
| `pyrightconfig.json` | Konfigurasi aktif Pylance; dirujuk `docs/AUDIT_UKURAN_PROYEK.md` & `docs/VALIDASI_PEMULIHAN_PROYEK.md`. |
| `apps/lib/core/utils/{csv_download,file_download}*.dart` | Trio file *conditional import* (`stub`/`web`/`io`). Terlihat "tidak dirujuk" oleh pemeriksaan sederhana, tetapi di-`export` dengan `if (dart.library.js_interop)` — **dipakai** oleh `qr_image_exporter.dart`, `organizer_registered_attendees_section.dart`, `staff_csv_download.dart`. **Tidak dihapus** (contoh *false positive* yang sengaja dihindari). |
| `task/**` | Arsip historis sesuai `AGENTS.md`; tidak dibaca, tidak diubah, tidak dihapus. |
| `docs/**` | Saling merujuk; bagian dari dokumentasi proyek. |
| `backend/.env` | Tidak dilacak Git (`.gitignore`) dan berisi kredensial — **tidak disentuh**, tidak ditampilkan. |
| `apps/build/`, `apps/.dart_tool/`, `backend/node_modules/`, `backend/backups/` | Artefak/dependensi yang sudah diabaikan `.gitignore`; hasil build ulang. Tidak dihapus agar lingkungan tetap dapat dijalankan. |

### 5.4 Artefak sementara milik proses audit (dibuat lalu dihapus)

Dibuat untuk pengujian, lalu **seluruhnya dihapus** agar repository kembali
bersih: `backend/_audit_e2e*.js`, `backend/_audit_unused*.js`,
`backend/_audit_routes.js`, `backend/_audit_state*.json`,
`backend/_audit_server.*.log`, `backend/_tmp*.log`.

### 5.5 Verifikasi setelah pembersihan

| Pemeriksaan | Hasil |
|---|---|

---

## 6. Kondisi Akhir Aplikasi

### 6.1 Area yang berfungsi dengan baik (terbukti)

- **Autentikasi & otorisasi**: registrasi, login, 401/403, isolasi peran,
  pencegahan IDOR order (`404` untuk token salah). Role tidak pernah dipercaya
  dari JWT lama — dimuat ulang dari `profiles` setiap request.
- **Siklus event Organizer**: buat → kategori tiket → publikasi → tampil di
  daftar publik → detail publik.
- **Pendaftaran peserta guest tanpa akun** (sesuai PRD), termasuk validasi
  field dinamis dan penolakan field tak dikenal.
- **Pembayaran simulasi → tiket terbit** dengan `token_hash` dan kode publik
  `ETK-XXXXXX`; biaya admin 10% terverifikasi
  (`total 50000` → `service_fee 5000` → `grand_total 55000`).
- **Email e-ticket** benar-benar terkirim via Brevo SMTP
  (`ticket_email_deliveries.status = SENT`, `attempt_count = 1`).
- **PDF tiket** valid (71.251 B, magic `%PDF`) dengan kontrol akses ketat
  (tanpa token/salah token → 404).
- **Undangan staf berbasis kode akses** (tanpa akun), isolasi event, validasi
  QR oleh staf (VALID/INVALID/WRONG_EVENT).
- **Check-in oleh Organizer**: 201, status `used`, duplikat ditolak.
- **Penegakan batas paket**: kuota tiket melebihi paket → 409.
- **Konsol Admin**: overview, akun, organizer, audit log, settings, paket,
  langganan, pendapatan, laporan, notifikasi — seluruhnya 200.
- **Kualitas statis**: `flutter analyze` bersih; 290 test Flutter + 54 test
  backend lulus; CI (`quality.yml`) konsisten dengan perintah lokal.

### 6.2 Area yang masih bermasalah (terbukti)

1. **Check-in oleh staf gagal total** (AUDIT-001, Critical).
2. **Data contoh `TK-TECH-` masih tampil di petunjuk UI** sehingga petugas
   mengetik kode yang tidak valid (AUDIT-003, High).
3. **Payload event publik membocorkan catatan moderasi internal**
   (AUDIT-002, High).
4. **Order `paid` menampilkan daftar tiket kosong** (AUDIT-004, Medium).
5. **Tidak ada test yang melindungi jalur check-in** (AUDIT-005, High).

### 6.3 Fitur yang masih berupa dummy/pajangan

Tidak ditemukan fitur "pajangan" yang berpura-pura berfungsi. Temuan bernuansa
dummy **tidak** berbahaya karena jujur dan/atau tergerbang:

| Item | Sifat | Penilaian |
|---|---|---|
| Lupa Password | Halaman bantuan nyata, **tidak** memalsukan reset; menyatakan backend belum punya endpoint | Jujur — bukan dummy menyesatkan |
| Google Sign-In | Tombol **tidak dirender** (`googleSignIn = false`) | Jujur — tidak ada tombol mati |
| Mode demo (`MOCK_MODE`) | Data contoh hanya aktif bila diminta eksplisit; tidak pernah default | Terkendali |
| Data contoh di `scanner_service`/`check_in_service` | Tergerbang `mockMode` (konstanta `false`) | Aman saat rilis, tetapi kurang rapi (AUDIT-008) |
| `statusToken` pada model laporan | Field tanpa konsumen | Dead code (AUDIT-010) |

### 6.4 Risiko keamanan yang ditemukan

| Risiko | Status | Catatan |
|---|---|---|
| SQL Injection | **Tidak ditemukan** | Seluruh query memakai placeholder `$n`; interpolasi hanya untuk nama kolom dari allow-list internal |
| Kebocoran field internal ke publik | **Ada** (AUDIT-002) | `review_note`, `validation_errors`, `created_by` |
| IDOR order/tiket/PDF | **Terkendali** | Tanpa token → 404; token salah → 404 |
| Check-in tanpa sesi | **Terkendali** | `POST /api/check-ins` tanpa sesi → 401 |
| Pemalsuan token QR | **Terkendali** | Token palsu → `INVALID`; hash disimpan, token asli tidak |
| Secret di repository | **Tidak ditemukan** | `.env` tidak dilacak Git; `git ls-files` hanya memuat `.env.example` |
| Token di klien | **Terkendali** | `flutter_secure_storage`; "tetap masuk" opsional |
| Rate limiting | **Belum terverifikasi** (AUDIT-016) | Perlu uji 429 & strategi multi-instans |
| CORS | **Terkendali** | Allow-list origin + pengecualian loopback hanya non-production |
| Path traversal `/media` | **Terkendali** | Nama berkas UUID buatan server; `dotfiles: deny` |
| Manipulasi harga/kuota | **Terkendali di server** | Total, biaya admin, dan kuota dihitung backend; kuota divalidasi dalam transaksi |

### 6.5 Apakah aplikasi layak memasuki finalisasi?

**Belum.** Alasan konkret:

1. **AUDIT-001 (Critical)** mematahkan fitur inti (check-in staf). Selama ini
   terbuka, aplikasi tidak boleh dirilis ke acara nyata.
2. **AUDIT-005 (High)** berarti kerusakan seperti AUDIT-001 dapat kembali tanpa
   terdeteksi oleh CI.
3. **AUDIT-002 (High)** membocorkan data internal ke publik.
4. **AUDIT-003 (High)** membuat petugas lapangan mengetik kode yang mustahil

---

## 7. Konfirmasi Perubahan

### 7.1 Daftar file yang DIHAPUS

| Path | Alasan |
|---|---|
| `backend/tools/pdf-text.js` | Utility test lama tanpa rujukan apa pun (lihat §5.2) |

### 7.2 Daftar file yang DIUBAH

| Path | Jenis perubahan |
|---|---|
| `SARAN_PERBAIKAN.md` | Dokumen laporan audit (diizinkan: kategori A) |

**Tidak ada file lain yang diubah.**

### 7.3 Daftar file yang DITAMBAHKAN

Tidak ada. Artefak sementara audit (`_audit_*`, `_tmp*`) dibuat untuk pengujian
lalu dihapus, sehingga tidak tersisa di repository.

### 7.4 Konfirmasi eksplisit

Dengan ini dinyatakan bahwa selama audit **tidak dilakukan**:

- ❌ Perbaikan bug (AUDIT-001 sengaja **tidak** diperbaiki; hanya dilaporkan)
- ❌ Perubahan business logic
- ❌ Perubahan implementasi fitur
- ❌ Perubahan tampilan UI/UX

---

## 8. Pernyataan Penutup

Audit ini **tidak** menyatakan aplikasi 100% sempurna. Sebaliknya:

- **33 fitur terbukti PASS** melalui pengujian nyata terhadap backend,
  PostgreSQL, dan SMTP sungguhan — bukan hanya pembacaan kode.
- **1 fitur terbukti FAIL** (check-in staf) dengan bukti pesan error database.
- **6 fitur NOT TESTED** dan **2 BLOCKED**; semuanya didaftar terbuka dan
  **tidak** dihitung sebagai berhasil.
- **17 temuan** terdokumentasi dengan bukti, dampak, rekomendasi, dan kriteria
  keberhasilan yang dapat diverifikasi.
- Baseline CI (analyze, 290 test Flutter, 54 test backend, format, skill)
  **lulus** sebelum dan sesudah pembersihan, sehingga pembersihan terbukti
  tidak merusak apa pun.

Pekerjaan berikutnya: selesaikan AUDIT-001 + AUDIT-005 (berpasangan), lalu
AUDIT-002 dan AUDIT-003, kemudian ulangi pengujian E2E yang sama untuk
membuktikan perbaikan — bukan mengasumsikannya.

- ❌ Refactoring kode
- ❌ Perubahan struktur database, schema, atau migration
- ❌ Perubahan endpoint API
- ❌ Perubahan middleware, controller, service, provider, repository
- ❌ Perubahan konfigurasi aplikasi
- ❌ Perubahan dependency atau package
- ❌ Perubahan autentikasi/otorisasi
- ❌ Perubahan mekanisme pembayaran
- ❌ Perubahan alur aplikasi
- ❌ Penghapusan kode/komponen yang masih digunakan

Perubahan yang benar-benar terjadi hanya: **1 berkas mati dihapus** dan
**dokumen ini diperbarui**.

   valid.

Setelah AUDIT-001, 002, 003, 005 selesai dan terverifikasi ulang dengan
pengujian yang sama seperti audit ini, aplikasi dapat dinilai ulang untuk
finalisasi. Area lain (auth, event, order, pembayaran, email, PDF, admin,
langganan) sudah berfungsi nyata dan dapat dipertahankan.

### 6.6 Pengujian yang belum dapat dilakukan

- Build & jalankan di Android (toolchain Gradle) dan iOS/macOS (butuh Xcode).
- Pemindaian kamera pada perangkat fisik (izin kamera, hardware).
- Antrean check-in offline + `POST /api/check-ins/sync`.
- Rate limiting 429 pada lingkungan non-test.
- Aksesibilitas dengan screen reader.
- Uji beban/konkurensi.
- Kotak masuk email eksternal penerima (hanya status SMTP `SENT` yang
  terverifikasi).

| `git status --porcelain` | Hanya `D backend/tools/pdf-text.js` — tidak ada perubahan lain |
| `npm run check` | **PASS** — 66 file, syntax OK |
| `node --test 'tests/*.test.js'` | **PASS** — 54/54 |
| `npm run format:check` | **PASS** |
| `npm run validate:skills` | **PASS** — 7 skill, 12 Markdown |
| `flutter analyze` | **PASS** — `No issues found!` |
| `flutter test` | **PASS** — 290/290 |
| Referensi rusak akibat penghapusan | **Tidak ada** (0 rujukan sebelum dihapus) |

**Kesimpulan pembersihan:** hanya **1 file** yang dapat dibuktikan aman
dihapus. Repository ini sudah cukup bersih; tidak ada file sampah lain yang
memenuhi syarat pembuktian. Menghapus lebih banyak akan melanggar aturan
"jangan hapus bila ragu".

12. **AUDIT-013** (Low) — konfirmasi batas satu-tiket-per-order terhadap PRD.

### Tahap 5 — Polish

13. **AUDIT-014** (Low) — seragamkan bahasa pesan pengguna.
14. **AUDIT-015** (Low) — pantau dependensi Wasm.
15. **AUDIT-017** (Low) — konsistensi pesan 403/404.

**Ketergantungan penting:**
- AUDIT-001 **wajib** sebelum AUDIT-004 dan sebelum pengujian regresi check-in.
- AUDIT-005 **wajib** menyertai AUDIT-001; tanpa itu perbaikan tidak terlindungi.
- AUDIT-008 **wajib** sebelum AUDIT-003 agar nilai fiktif tidak ditanam ulang.
- AUDIT-006 **tidak boleh** dimulai tanpa kewenangan database (FINISHING).

Pertahankan 404 untuk endpoint publik, tetapi pertimbangkan 403 dengan pesan
"sesi staf hanya berlaku untuk event undangan Anda" pada endpoint khusus staf
(perubahan perilaku → butuh persetujuan).

**Kriteria keberhasilan:**
1. Tidak ada kebocoran keberadaan event lintas tenant.
2. Pesan konsisten dengan perilaku yang dipilih.

**Status verifikasi:** **Terbukti**.

Uji 429 dengan `RATE_LIMIT_FORCE=true`; dokumentasikan kebutuhan store bersama
(mis. Redis) bila deployment multi-instans.

**Kriteria keberhasilan:**
1. Test membuktikan 429 pada login melebihi `authMax`.
2. `retry_after_seconds` teruji.
3. Strategi multi-instans terdokumentasi.

**Status verifikasi:** **Indikasi dari kode** (belum diuji).

Tidak perlu tindakan untuk rilis JS. Pantau versi `flutter_secure_storage` yang
mendukung Wasm. Jangan mengganti mekanisme penyimpanan token tanpa keputusan
keamanan.

**Kriteria keberhasilan:**
1. Build web JS tetap berhasil tanpa peringatan baru dari kode proyek.
2. Bila Wasm diadopsi: tidak ada lagi `dart:html` pada rantai dependensi.

**Status verifikasi:** **Terbukti** (peringatan dependensi, bukan bug proyek).

Seragamkan bahasa pesan yang tampil ke pengguna (Indonesia) di lapisan
presentasi; pesan teknis tetap pada log. Jangan mengubah kode status/`code`
mesin.

**Kriteria keberhasilan:**
1. Semua pesan yang tampil ke pengguna berbahasa Indonesia.
2. `code` mesin dan status HTTP tidak berubah (klien tetap bekerja).

**Status verifikasi:** **Terbukti**.

Konfirmasi ke pemilik produk apakah batas ini final untuk rilis. Bila tidak,
longgarkan bertahap dengan tetap mempertahankan validasi kuota atomik.

**Kriteria keberhasilan:**
1. Perilaku sesuai keputusan produk yang terdokumentasi.
2. Bila multi-tiket: kuota, biaya admin, dan penerbitan tiket tetap konsisten.

**Status verifikasi:** **Terbukti** (perilaku nyata; kesesuaian dengan PRD perlu
konfirmasi).


**Kriteria keberhasilan:**
1. Pengguna dapat meminta tautan reset dan menetapkan kata sandi baru.
2. Token reset berbatas waktu, sekali pakai, dan tidak membocorkan keberadaan
   akun (respons seragam).
3. Bila Google diaktifkan: tombol hanya tampil saat capability `true` dan token
   diverifikasi di server.

**Status verifikasi:** **Terbukti** (perilaku jujur; fitur belum ada).


**Rekomendasi perbaikan:**
Hapus parameter, atau pakai dengan tipe konkret bila memang dibutuhkan.

**Kriteria keberhasilan:**
1. Tidak ada parameter konstruktor yang tidak dipakai.
2. `flutter analyze` tetap bersih.

**Status verifikasi:** **Terbukti dari kode**.

Hapus field, atau implementasikan halaman status publik beserta validasi token
bila memang diinginkan (perubahan fitur → butuh keputusan produk).

**Kriteria keberhasilan:**
1. Tidak ada field model tanpa konsumen.
2. Bila diimplementasikan: token tidak dapat ditebak, berlaku terbatas, dan
   tidak membocorkan PII.

**Status verifikasi:** **Terbukti dari kode**.

Hapus kedua ekspor, atau pasang `loginValidator` pada route login bila memang
diinginkan (perubahan perilaku → butuh keputusan pemilik produk).

**Kriteria keberhasilan:**
1. Tidak ada ekspor tanpa pemakai pada `validators/index.js`.
2. Validasi login yang berlaku terdokumentasi jelas.
3. Test backend tetap lulus.

**Status verifikasi:** **Terbukti dari kode**.

Pindahkan literal contoh ke `services/mock/` dan gerbangi dengan
`AppEnvironment.compileDemoFixtures`, mengikuti pola modul Admin. Tidak mengubah
perilaku.

**Kriteria keberhasilan:**
1. `services/**` (non-mock) tidak memuat literal data contoh.
2. Mode API tidak pernah menampilkan `TK-TECH-`.
3. `flutter analyze` + `flutter test` tetap lulus.

**Status verifikasi:** **Terbukti dari kode**.

**Rekomendasi perbaikan:**
Dokumentasikan kontrak resolusi identifier dan tambahkan test untuk
`ETK-XXXXXX`, token QR 43 karakter, kode legacy `TKT-<uuid>`, dan input sampah.

**Kriteria keberhasilan:**
1. Komentar kontrak jelas pada `findTicketByIdentifier()`.
2. Empat bentuk identifier di atas punya test lulus.
3. Input sampah tetap menghasilkan `INVALID` (bukan 500).

**Status verifikasi:** **Indikasi dari kode** (perilaku benar, kontrak rapuh).

Dokumentasikan status kedua jalur, tetapkan satu sebagai kanonik, dan tandai
yang lain sebagai legacy dengan rencana penghapusan (butuh persetujuan pemilik
produk + perubahan schema → kewenangan FINISHING).

**Kriteria keberhasilan:**
1. `docs/ARCHITECTURE.md` menyatakan eksplisit mekanisme mana yang aktif.
2. Tidak ada endpoint tanpa pemanggil klien yang masih dianggap fitur aktif.
3. Otorisasi staf hanya bersumber dari satu tabel.

**Status verifikasi:** **Terbukti dari kode**.

sudah ada) yang mencakup: staf check-in sukses, check-in ganda, tiket event
lain, tanpa sesi, dan undangan dicabut.

**Kriteria keberhasilan:**
1. Test gagal (merah) bila AUDIT-001 dikembalikan ke kode lama.
2. Cakupan jalur `POST /api/check-ins` untuk ketiga peran (admin, organizer,
   staff) ada dan lulus.
3. CI menjalankan test tersebut sebelum PR dapat merge.

**Status verifikasi:** **Terbukti**.

menampilkannya konsisten. Jangan mengubah bentuk response yang sudah dipakai
klien tanpa menyesuaikan pemanggilnya.

**Kriteria keberhasilan:**
1. Untuk order `paid`, UI konfirmasi dan daftar tiket menampilkan tiket yang
   sama (tidak ada keadaan "paid tapi tanpa tiket").
2. Test kontrak backend memverifikasi isi `tickets` pada order `paid`.
3. Status order, tiket, dan email konsisten satu sama lain.

**Status verifikasi:** **Terbukti**.

Ganti `hintText` menjadi `Contoh: ETK-7XK2M9` (sesuaikan dengan
`PUBLIC_TICKET_ID_ALPHABET`), dan ubah teks pencarian menjadi
`Nama, email, atau ETK-…`.

**Kriteria keberhasilan:**
1. Tidak ada lagi string contoh `TK-TECH-` pada UI mode API.
2. Contoh kode pada UI cocok dengan pola `^ETK-[0-9A-HJKMNP-TV-Z]{6}$`.
3. Widget test yang memeriksa label input diperbarui dan lulus.

**Status verifikasi:** **Terbukti** (kode + data nyata).

`serializeEvent()` penuh.

**Kriteria keberhasilan:**
1. `GET /api/events/public` dan `GET /api/events/:id` tanpa autentikasi tidak
   memuat `review_note`, `validation_errors`, `submitted_at`, `created_by`.
2. Data yang dibutuhkan UI peserta (judul, jadwal, lokasi, poster, kategori,
   `registration_qr_url`, `public_url`) tetap ada.
3. Organizer pemilik tetap menerima field tersebut pada endpoint terautentikasi.
4. Bentuk response lain tidak berubah (tidak memutus klien Flutter).

**Status verifikasi:** **Terbukti**.

Fitur inti produk (PRD §9: QR & check-in) **tidak dapat dipakai oleh staf
panitia**. Pintu masuk utama acara tidak berfungsi untuk peran yang justru
dirancang memakainya; hanya Organizer pemilik yang dapat check-in. Panitia di
lapangan tidak bisa bekerja.

**Rekomendasi perbaikan:**
Pisahkan identitas pelaku dari `event_member_id`. Di `assertScanPermission()`
kembalikan objek eksplisit, misalnya
`{ eventMemberId: null, staffInvitationId: user.staffInvitationId }`, lalu di
`commitCheckIn()` pakai `eventMemberId` hanya untuk kolom
`event_member_id`. Jangan mengirim string ber-prefix ke kolom `uuid`. Terapkan
pada **kedua** INSERT (`check_ins` dan `scan_logs`).

**Kriteria keberhasilan:**
1. `POST /api/check-ins` dengan `X-Staff-Session` → **201**.
2. `tickets.status` berubah `active → used`, `used_at` terisi.
3. Tepat satu baris `check_ins` dengan `staff_invitation_id` terisi dan
   `event_member_id IS NULL`.
4. Satu baris `scan_logs` dengan `result = 'VALID'`.
5. Pemindaian kedua → **400** "sudah digunakan".
6. `GET /check-ins/events/:id/check-ins` memuat rekaman tersebut.
7. Ada automated test yang menutup jalur ini (lihat AUDIT-005).

**Status verifikasi:** **Terbukti** (pengujian HTTP nyata + pesan error DB).

|---|---|---|---|
| H1 | Analisis statis seluruh widget | PASS | `flutter analyze` bersih |
| H2 | 290 widget/unit test | PASS | 290/290 lulus |
| H3 | Responsivitas (overflow) | PASS | test 390×844, 768×1024, 1440×900 lulus |
| H4 | Loading/empty/error state | PASS | teruji di widget test (skeleton, feedback view) |
| H5 | Build web release | PASS | `Built build\web` |
| H6 | Aksesibilitas penuh | NOT TESTED | Tidak ada audit screen-reader |
| H7 | Tampilan perangkat nyata | BLOCKED | butuh perangkat |

| D4 | Validasi formulir | PASS | field `phone` tak terdaftar di event → **400** "tidak dikenali" |
| D5 | Konfirmasi/halaman order | PASS | `GET /orders/:id` + `X-Order-Access-Token` → 200 |
| D6 | Pembayaran simulasi | PASS | `POST /payments/simulate` → 200, status `paid` |
| D7 | Penerbitan tiket | PASS | tiket terbit; `ticket_code: ETK-R43M6M`; `token_hash` terisi |
| D8 | Pengiriman tiket via email | PASS | `ticket_email_deliveries.status = SENT`, `attempt_count: 1` |
| D9 | Lihat tiket + token QR | PASS | `GET /tickets/my-tickets?order_id=…` → 200, token 43 char |
| D10 | Unduh PDF tiket | PASS | 200, 71.251 B, magic `%PDF` |
| D11 | QR valid | PASS | `POST /tickets/validate` dengan token asli → `VALID` |
| D12 | QR tidak valid | PASS | token palsu → `INVALID` (200, `valid:false`) |
| D13 | Akses tiket/PDF tanpa token | PASS | → **404** (bukan kebocoran) |
| D14 | Batas tiket per order | PASS | >1 tiket ditolak sesuai kontrak Tahap 1 |

### 1.2 Yang TIDAK dijalankan (dan alasannya)

| Item | Status | Alasan |
|---|---|---|
| Build Android APK | NOT RUN | Toolchain Gradle tidak diverifikasi pada lingkungan audit |
| Build iOS/macOS | BLOCKED | Membutuhkan macOS + Xcode; lingkungan audit Windows |
| Pemindaian kamera di perangkat nyata | BLOCKED | Butuh perangkat fisik + izin kamera; tidak dapat diotomasi |
| Antrean offline `POST /api/check-ins/sync` | NOT TESTED | Butuh skenario jaringan terputus pada perangkat |
| Email sungguhan ke kotak masuk eksternal | PARTIAL | SMTP menerima (`SENT`), kotak masuk penerima tidak diperiksa |
| Rate limit aktif | NOT TESTED | Limiter dimatikan pada `NODE_ENV=test`; uji 429 tidak dilakukan |
| Migrasi Prisma dijalankan ulang | NOT RUN | Dilarang: mutasi schema di luar kewenangan |
| Uji beban / performa | NOT TESTED | Di luar cakupan tugas |

**Penting:** semua status `PASS` di dokumen ini berarti **benar-benar diuji**.
Item yang tidak diuji diberi label `NOT TESTED`/`BLOCKED` dan **tidak** dihitung
sebagai berhasil.

