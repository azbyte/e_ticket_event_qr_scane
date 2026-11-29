# Sistem kerja AI — susunan, pengukuran, dan batasnya

Dokumen ini mencatat **bagaimana** sistem kerja AI di repository ini disusun,
apa yang dioptimalkan, dan hasil pengukurannya. Aturan yang mengikat tetap
[`AGENTS.md`](../AGENTS.md); dokumen ini tidak menambah aturan baru.

## Komponen

| Komponen | Lokasi | Peran |
|---|---|---|
| Instruksi wajib | [`AGENTS.md`](../AGENTS.md) | aturan, kelas tugas S/M/L, anggaran konteks, verifikasi |
| Katalog skill | [`SKILL.md`](../SKILL.md) | routing skill (satu sumber) |
| Skill | `.agents/skills/*/SKILL.md` (7) | prosedur per cakupan, dimuat sesuai kebutuhan |
| Gate kualitas | [`PR_QUALITY_GATE.md`](../PR_QUALITY_GATE.md), `.githooks/pre-push`, `.github/workflows/quality.yml` | pemeriksaan lokal = CI |
| Validator | `scripts/validate-skills.js` | frontmatter skill + link relatif katalog/skill/AGENTS/README/CONTRIBUTING/PR_QUALITY_GATE |
| Checks | `backend/scripts/check-syntax.js`, `backend/scripts/check-format.js`, `flutter analyze` | targeted (path) atau penuh |
| Editor | `.vscode/settings.json` (lokal, di-.gitignore) | interpreter Python + exclude indexing/pencarian |

Tidak ada MCP server, subagent, hook AI, atau custom instruction ekstensi di
repository ini. Seluruh perilaku AI berasal dari file Markdown di atas; pemuatan
otomatisnya bergantung pada IDE/assistant yang dipakai.

## Penyebab utama tugas sederhana terasa lambat

1. **Tidak ada triase tugas.** `AGENTS.md` lama mewajibkan membaca `README.md`,
   `PRD.md`, dan `docs/ARCHITECTURE.md` sebelum mengubah kode — ±70 KB (±17.500
   token) untuk setiap perubahan, termasuk perubahan satu label.
2. **Perintah Git tanpa scope.** Working tree repo ini besar (188 file berubah,
   121 file terhapus, ±29.000 baris terhapus): `git status --short` = 208 baris /
   11,2 KB per panggilan, `git diff` penuh jauh lebih besar. Instruksi lama meminta
   "periksa status/diff Git" di awal setiap tugas.
3. **Aturan terduplikasi di 4–6 dokumen** (routing skill, alias `lint`, protokol
   otonom, FROZEN, arsip `task/`). Setiap perubahan instruksi menuntut pembacaan dan
   penyuntingan berulang, dan rawan konflik antar dokumen.
4. **Tidak ada perintah check ter-scope**, sehingga pemeriksaan selalu selebar
   seluruh stack meski perubahan satu file.
5. **Output terminal tidak dibatasi.** Riwayat sesi menunjukkan sapuan seluruh repo
   dan bahkan SDK Flutter dengan ribuan baris hasil.

## Perubahan yang diterapkan

- `AGENTS.md`: kelas tugas **S/M/L** (baca–skill–rencana–verifikasi per kelas),
  anggaran konteks, verifikasi bertingkat, peta dokumen. Aturan keamanan, batas DB,
  FROZEN, dan protokol otonom dipertahankan.
- `SKILL.md`: kembali menjadi katalog routing saja; duplikasi routing backend dan
  protokol otonom dihapus (merujuk `AGENTS.md`).
- Skill: perintah targeted; `pr-quality-gate` membedakan mode targeted vs penuh;
  `workspace` melarang duplikasi aturan dan menunjuk dokumen ini untuk pencatatan.
- Tooling: `check-syntax.js` dan `check-format.js` menerima path (tanpa argumen tetap
  penuh, sama seperti CI); `validate-skills.js` juga memeriksa link dokumen instruksi.
- `README.md`, `CONTRIBUTING.md`, `PR_QUALITY_GATE.md`, `docs/ARCHITECTURE.md`:
  dirampingkan dan diselaraskan agar tidak bertentangan dengan `AGENTS.md`.
- `.vscode/settings.json`: `search.exclude`/`files.watcherExclude` untuk `build`,
  `.dart_tool`, `node_modules`, `backend/.venv`, dan `task/`.

## Pengukuran

Metode: ukuran teks diukur langsung (karakter), estimasi token memakai ±4 karakter
per token. **Tidak ada telemetri token/waktu berpikir model** di lingkungan ini, jadi
angka token adalah estimasi, bukan hasil pengukuran provider.

| Skenario | Sebelum | Sesudah |
|---|---|---|
| Konteks wajib sebelum menyentuh kode | AGENTS+README+PRD+ARCHITECTURE = 70.191 karakter (±17.500 token) | AGENTS saja 12.015 karakter (±3.000 token); PRD/ARCHITECTURE hanya bagian terkait |
| Perintah Git pembuka | `git status --short` 208 baris / 11,2 KB | `git status --short -- <path>` + `git diff --stat`, beberapa baris |
| Check backend untuk 1 file | `npm run check` 5,4 s (66 file) | `node scripts/check-syntax.js <file>` 0,17 s |
| `flutter analyze` | 9,7 s penuh | 8,4 s per folder — **tidak lebih cepat** karena startup analyzer dominan; dipakai untuk output lebih fokus, bukan menghemat waktu |
| Dokumen instruksi | AGENTS 8.312 · SKILL 3.125 · skill total 11.891 karakter | AGENTS 12.015 · SKILL 2.575 · skill total 13.367 karakter |

Catatan jujur: total teks instruksi **sedikit bertambah** (panduan kelas tugas dan
perintah targeted), tetapi konteks yang dimuat per tugas sederhana turun dari ±17.500
token menjadi ±3.000 token dan tidak ada lagi pembacaan dokumen berulang. Untuk tugas
kompleks (kelas L) beban konteks hampir tidak berubah — memang disengaja.

## Batas yang tidak dapat dioptimalkan dari repository

- **Model dan tingkat reasoning**, context window, serta latensi inferensi diatur di
  klien AI/ekstensi, bukan di repository.
- **Indexing/pencarian** VS Code hanya bisa diringankan lewat `.vscode/settings.json`
  (lokal, tidak di-commit); perilaku extension tetap di luar kendali repo.
- **Eksekusi `flutter analyze`** didominasi startup analyzer (±8–10 s), bukan jumlah file.
- **Waktu berpikir model** tidak terlihat oleh alat ukur lokal; angka waktu di atas
  hanya mengukur perintah shell.
- **Pemuatan skill otomatis** tidak dijamin: mekanismenya bergantung pada IDE.

## Temuan lingkungan yang sengaja tidak diubah

- Working tree berisi 188 file berubah / 121 file terhapus / 28 file untracked. Ini
  memperlambat setiap perintah Git dan sebaiknya di-commit atau di-stash sebelum
  memulai tugas AI baru. Perubahan itu bukan milik pekerjaan audit, jadi tidak disentuh.
- Ada file untracked di root hasil perintah shell yang salah kutip (namanya berisi
  potongan perintah `flutter build web ...`). Hapus manual setelah dipastikan isinya
  log, bukan data.
- Git mencetak peringatan `LF will be replaced by CRLF` pada hampir setiap perintah
  karena `.gitattributes` hanya mengatur `.githooks/pre-push`. Menormalkan seluruh
  line ending akan membuat diff besar; belum dilakukan.

