# Katalog skills proyek E-Ticket

Aturan wajib dan protokol kerja ada di [`AGENTS.md`](AGENTS.md). File ini hanya
katalog routing: pilih skill sesuai cakupan tugas, muat seperlunya, lalu
verifikasi arahannya terhadap source aktual dan bagian terkait
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

| Skill | Kapan digunakan | Kelas tugas lazim |
|---|---|---|
| [flutter-ui](.agents/skills/flutter-ui/SKILL.md) | UI/state Flutter; bersama backend hanya jika perubahan juga menyentuh tampilan atau integrasinya | S–M |
| [backend-api](.agents/skills/backend-api/SKILL.md) | Endpoint Express, middleware, auth, role, validasi, persistence Supabase | M–L |
| [review](.agents/skills/review/SKILL.md) | Review diff Flutter maupun backend: kontrak, regresi, akses kontrol | M–L |
| [pr-quality-gate](.agents/skills/pr-quality-gate/SKILL.md) | Validasi targeted sesuai dampak, atau gate lengkap sebelum PR | M–L |
| [debug](.agents/skills/debug/SKILL.md) | Reproduksi dan diagnosis bug Express/API maupun Flutter | M–L |
| [requirements](.agents/skills/requirements/SKILL.md) | Requirement, role, acceptance criteria, kontrak API/data | M–L |
| [workspace](.agents/skills/workspace/SKILL.md) | Memelihara instruksi, skill, tooling, konfigurasi, dokumentasi developer | S–M |

## Aturan pemilihan

- Muat 1–3 skill per tugas; jangan menjalankan seluruh prosedur untuk setiap
  perubahan. Tugas kelas S (lihat `AGENTS.md` §1) tidak wajib memuat skill.
- Perubahan UI saja: `flutter-ui`. Backend saja: `backend-api`. Bila keduanya
  berubah, muat keduanya; tambahkan `requirements` bila perilaku/role/kontrak
  berubah.
- Bug: mulai dari `debug`; tambahkan `backend-api` atau `flutter-ui` bila
  perbaikan menyentuh endpoint, authorization, validasi, persistence, atau state UI.
- Validasi iterasi: `pr-quality-gate` mode targeted. Sebelum PR: mode penuh.
- Instruksi/skill/tooling: `workspace`.
- Skill tidak dimuat otomatis oleh semua IDE; panggil sesuai kebutuhan tugas dan
  jangan menganggap folder `.agents/skills/` sudah termuat runtime.

## Eksekusi tugas developer

Untuk perintah "Kerjakan Developer N Tahap M", "Lanjutkan tugas Developer N", atau
"Perbaiki bug tahap sebelumnya", ikuti protokol di [`AGENTS.md`](AGENTS.md) §2:
perintah pemilik proyek adalah otorisasi implementasi, keputusan teknis diambil
mandiri tanpa approval tambahan, dan skill dipilih sesuai cakupan pekerjaan.
Developer 1 Tahap 1 berstatus FROZEN dan tidak dikerjakan ulang. `task/` adalah
arsip historis yang tidak dibaca secara default.

