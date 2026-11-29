# DESAIN.MD --- Login & Register E-Ticket Event

## 1. Tujuan

Dokumen ini menjadi acuan implementasi ulang tampilan halaman **Login**
dan **Register** pada aplikasi E-Ticket Event berdasarkan gambar
referensi `referensi-login-register.png`.

Implementasi harus mengikuti identitas visual aplikasi yang sudah ada.
Desain referensi bukan alasan untuk mengganti design system, font, warna
global, struktur navigasi, atau arsitektur aplikasi.

**Prinsip utama:** - Adaptasikan desain ke proyek yang ada, jangan
membuat sistem UI baru jika sistem yang setara sudah tersedia. - Gunakan
kembali properti, token, tema, komponen, helper, dan aset yang sudah
ada. - Pertahankan seluruh perilaku autentikasi dan integrasi backend
yang sudah berjalan. - Perubahan difokuskan pada UI/UX Login dan
Register, kecuali penyesuaian teknis kecil memang diperlukan.

## 2. Referensi visual

Gunakan `referensi-login-register.png` sebagai referensi visual utama.
Referensi menggambarkan dua halaman berdampingan:

-   Login: header gradasi hitam ke oranye, ilustrasi tiket, formulir
    email/nomor HP dan password, opsi tetap masuk, lupa password, tombol
    masuk, Google, dan tautan daftar.
-   Register: header dengan gaya yang sama, ilustrasi tiket, formulir
    nama lengkap, email, password, konfirmasi password, tombol daftar,
    Google, dan tautan masuk.

Gambar merupakan acuan komposisi dan gaya, bukan spesifikasi ukuran
piksel yang wajib disalin mentah-mentah. Sesuaikan ukuran, jarak, dan
tipografi dengan breakpoint serta sistem layout proyek.

## 3. Identitas visual yang dituju

### 3.1 Warna dan gradasi

Arah visual yang diinginkan: - Hitam pekat / charcoal sebagai sisi gelap
gradasi. - Oranye utama aplikasi sebagai warna transisi dan aksen. -
Oranye lebih terang sebagai ujung gradasi. - Putih atau warna surface
proyek untuk latar utama. - Warna teks mengikuti tema proyek agar
kontras dan mudah dibaca.

Header utama dan tombol aksi dapat menggunakan gradasi **hitam →
oranye**. Namun, jangan menebak atau menetapkan kode warna baru sebelum
memeriksa proyek. Cari dan gunakan nilai warna yang sudah menjadi
identitas aplikasi, misalnya dari ThemeData, ColorScheme, constants,
design tokens, atau komponen tema yang sudah ada.

Jika proyek sudah memiliki gradasi resmi, gunakan atau adaptasikan
gradasi tersebut. Jika belum ada, buat properti gradasi lokal yang
konsisten dengan warna utama proyek dan hindari mengubah warna global
aplikasi.

### 3.2 Font dan tipografi

-   Gunakan font family yang sudah dipakai aplikasi.
-   Gunakan kembali text theme/style yang sudah tersedia.
-   Jangan menambahkan font eksternal atau mengganti font global hanya
    untuk halaman autentikasi.
-   Judul halaman harus jelas dan dominan; label dan hint harus mudah
    dibaca.
-   Pastikan ukuran teks nyaman pada layar ponsel dan tidak terlalu
    kecil pada web.

### 3.3 Bentuk komponen

Adaptasikan karakter berikut dengan komponen yang sudah tersedia: -
Header dengan sudut bawah membulat dan gradasi hitam-oranye. - Ilustrasi
tiket di area header. - Input berbentuk rounded/pill dengan ikon yang
relevan. - Tombol utama rounded dengan gradasi. - Tombol Google dengan
tampilan sekunder yang jelas. - Aksen oranye untuk tautan, checkbox,
fokus input, dan elemen interaktif. - Spasi antar elemen konsisten dan
tidak terlalu rapat.

Jangan membuat komponen duplikat jika proyek sudah memiliki komponen
input, button, card, atau auth field yang dapat digunakan kembali.

## 4. Spesifikasi halaman Login

Urutan dan elemen yang diharapkan:

1.  **Header**
    -   Nama aplikasi: `E Ticket`.
    -   Kalimat pendukung: `Temukan dan akses e-tiket acara favoritmu.`
    -   Ilustrasi tiket digital.
    -   Latar gradasi hitam ke oranye.
2.  **Judul halaman**
    -   `Selamat Datang`
3.  **Input identitas**
    -   Placeholder menyesuaikan dukungan autentikasi proyek, misalnya
        `Email atau Nomor HP`.
    -   Jangan mengubah jenis identitas yang diterima backend.
4.  **Input password**
    -   Placeholder `Password`.
    -   Sediakan kontrol tampil/sembunyikan password jika pola ini
        sesuai dengan komponen proyek.
5.  **Opsi tambahan**
    -   Checkbox `Tetap masuk` hanya jika fitur/persistensi sesi
        tersebut memang didukung.
    -   Tautan `Lupa Password?` hanya jika alur pemulihan password
        tersedia. Jika belum tersedia, jangan membuat tautan palsu atau
        alur semu.
6.  **Tombol utama**
    -   Label `Masuk`.
    -   Tampilkan loading state dan cegah pengiriman berulang ketika
        proses login berjalan.
7.  **Pemisah**
    -   Teks `atau lanjut dengan`
8.  **Login Google**
    -   Hanya tampilkan Google sebagai opsi social sign-in.
    -   Integrasikan dengan mekanisme Google Sign-In yang sudah tersedia
        di proyek.
    -   Jangan menampilkan Apple Login atau provider lain.
9.  **Navigasi bawah**
    -   `Belum punya akun? Daftar Sekarang`
    -   Arahkan ke halaman Register melalui sistem routing proyek.

## 5. Spesifikasi halaman Register

Urutan dan elemen yang diharapkan:

1.  **Header**
    -   Nama aplikasi: `E Ticket`.
    -   Kalimat pendukung: `Daftar sekarang untuk mengakses e-tiket.`
    -   Ilustrasi tiket digital.
    -   Gunakan gaya visual yang sama dengan Login.
2.  **Judul halaman**
    -   `Daftar Akun`
3.  **Formulir**
    -   `Nama Lengkap`
    -   `Email`
    -   `Password`
    -   `Konfirmasi Password`
4.  **Input password**
    -   Sediakan kontrol tampil/sembunyikan password.
    -   Konfirmasi password harus divalidasi agar sama dengan password.
5.  **Tombol utama**
    -   Label `Daftar`.
    -   Tampilkan loading state dan cegah pengiriman berulang.
6.  **Pemisah**
    -   Teks `atau lanjut dengan`
7.  **Daftar dengan Google**
    -   Hanya tampilkan Google.
    -   Gunakan alur Google Sign-In yang benar-benar tersedia.
8.  **Navigasi bawah**
    -   `Sudah punya akun? Masuk`
    -   Arahkan ke halaman Login.

## 6. Validasi dan perilaku

UI baru tidak boleh mengurangi validasi atau keamanan yang sudah
diterapkan.

Minimal pastikan: - Field wajib tidak boleh kosong. - Email mengikuti
validasi yang digunakan proyek. - Password mengikuti aturan backend atau
aturan autentikasi yang berlaku. - Konfirmasi password harus sama dengan
password. - Pesan error tampil dekat field terkait atau menggunakan pola
notifikasi proyek. - Error dari backend tetap ditangani dan ditampilkan
dengan bahasa yang mudah dipahami. - Tombol submit memiliki loading
state. - Input dan tombol memiliki state normal, fokus, error, disabled,
dan loading jika relevan. - Password tidak ditampilkan secara default. -
Jangan menyimpan password secara manual atau menambahkan mekanisme
autentikasi baru yang tidak diperlukan.

## 7. Responsivitas

### Mobile

-   Pertahankan pendekatan mobile-first.
-   Form harus nyaman digunakan dengan satu tangan.
-   Pastikan konten tetap dapat di-scroll ketika keyboard terbuka.
-   Hindari overflow horizontal dan elemen tertutup keyboard.
-   Header boleh menyesuaikan tinggi agar formulir tetap mudah
    dijangkau.

### Web / layar lebar

-   Gunakan batas lebar konten yang wajar dan konsisten dengan proyek.
-   Hindari form melebar memenuhi seluruh layar.
-   Pertahankan hirarki visual dan proporsi header.
-   Jika proyek memiliki pola auth layout khusus untuk web, adaptasikan
    desain ke pola tersebut tanpa merusak navigasi.

## 8. Aset ilustrasi tiket

-   Periksa terlebih dahulu aset gambar/ilustrasi yang sudah tersedia di
    proyek.
-   Prioritaskan aset tiket atau ilustrasi yang sudah digunakan
    aplikasi.
-   Jika belum ada, gunakan aset lokal yang sudah tersedia atau buat
    ilustrasi sederhana menggunakan pendekatan yang sesuai dengan stack
    proyek.
-   Jangan menggunakan URL gambar eksternal yang tidak stabil.
-   Jangan mengganti logo aplikasi dengan ilustrasi tiket.
-   Pastikan ilustrasi tidak mengganggu keterbacaan teks header.

## 9. Aturan pemanfaatan properti proyek

Sebelum coding, audit dan identifikasi:

-   ThemeData / ColorScheme / tema terang-gelap (jika ada).
-   Warna utama, warna aksen, warna surface, warna teks, dan gradasi
    yang sudah digunakan.
-   Font family, TextTheme, dan style typography.
-   Komponen input, tombol, checkbox, card, divider, dan icon.
-   Radius, spacing, ukuran, shadow, serta helper responsivitas.
-   Asset gambar, logo, dan ilustrasi.
-   Routing dan halaman autentikasi yang sekarang.
-   State management dan service autentikasi.
-   API endpoint, model request/response, token/session handling.
-   Validasi form dan mekanisme error handling.
-   Integrasi Google Sign-In jika tersedia.

Buat pemetaan singkat antara properti yang ditemukan dan elemen desain
yang akan menggunakannya. Jangan menggandakan konstanta atau membuat
design token baru jika padanannya sudah ada.

## 10. Batasan perubahan

Jangan: - Menghapus atau mengganti endpoint autentikasi tanpa alasan
teknis yang terbukti. - Mengubah skema database, kontrak API, atau
struktur backend untuk kebutuhan kosmetik. - Mengubah aturan
login/register yang sudah ditetapkan aplikasi. - Menghapus fitur
autentikasi yang masih digunakan. - Menambahkan Apple Login. - Membuat
tombol Google yang hanya dekoratif jika integrasinya tidak tersedia. -
Mengubah tema global dan tampilan halaman lain. - Menghapus file atau
komponen sebelum memastikan tidak digunakan. - Membuat duplikasi widget,
helper, atau style yang sebenarnya sudah tersedia. - Mengganti font atau
warna identitas aplikasi berdasarkan perkiraan.

Jika fitur seperti lupa password, Google Sign-In, atau tetap masuk belum
didukung, pertahankan perilaku yang benar dan laporkan keterbatasannya.
Jangan mengarang keberhasilan fitur.

## 11. Kriteria penerimaan

Implementasi dianggap selesai jika:

-   [ ] Login dan Register mengikuti arah visual referensi.
-   [ ] Header menggunakan gradasi hitam ke oranye yang sesuai dengan
    warna proyek.
-   [ ] Nama aplikasi dan seluruh teks menggunakan bahasa Indonesia
    sesuai spesifikasi.
-   [ ] Ilustrasi tiket sesuai identitas E-Ticket Event.
-   [ ] Register memiliki empat field yang diminta.
-   [ ] Hanya Google yang ditampilkan sebagai social sign-in.
-   [ ] Font dan komponen memanfaatkan design system proyek.
-   [ ] Login, Register, routing, API, dan state autentikasi tetap
    berfungsi.
-   [ ] Validasi, pesan error, dan loading state berfungsi.
-   [ ] Tampilan responsif di mobile dan web.
-   [ ] Tidak ada overflow, layout terpotong, atau keyboard menutupi
    field penting.
-   [ ] Tidak ada perubahan tidak relevan pada halaman lain.
-   [ ] Analisis statis dan pengujian yang relevan berhasil.

## 12. Catatan implementasi (full-screen)

Login, Register, dan Lupa Password memakai satu kerangka `AuthShell`
(`apps/lib/features/auth/widgets/auth_shell.dart`) dengan konsep *full-screen*:

- Tidak ada kartu yang mengambang; header gradasi menempel di tepi atas layar
  (termasuk area status bar) dan area formulir putih mengisi seluruh sisa layar.
- Transisi header → form memakai `ClipPath` bergelombang (`_WaveHeaderClipper`).
- Seluruh ukuran dihitung dari viewport oleh `AuthVisuals.layoutFor`
  (`AuthLayoutMetrics`): tinggi header, kedalaman gelombang, ukuran ilustrasi,
  tipografi merek, gutter, dan lebar maksimum kolom formulir. Tidak ada tinggi
  header atau lebar form yang dipatok untuk satu ukuran HP.
- **Tipografi proporsional layar.** `AuthVisuals.textScaleFor` menghitung faktor
  dari sisi terpendek layar relatif `textReferenceSize` (390 px), dibatasi
  0.90–1.15. Faktor itu diterapkan lewat `MediaQuery.textScaler` di `AuthShell`,
  sehingga seluruh teks (judul, deskripsi, input, helper, pesan error, tombol,
  tautan) ikut menyesuaikan tanpa perlu mengubah setiap `TextStyle`.
  Pengaturan ukuran teks sistem tetap dihormati karena nilainya digabung
  (`AuthVisuals.resolveTextScaler`), bukan ditimpa.
- Keyboard terbuka: `MediaQuery.viewInsets.bottom` mengecilkan header hingga
  45 %, dan area formulir selalu berada di dalam `SingleChildScrollView`.
- Layar lebar (≥ 900 × 560): header tetap penuh lebar, isi header dan kolom
  formulir dipusatkan dengan lebar terbatas (520 px), bukan kartu kecil.
- Header sangat pendek (mis. ponsel landscape + keyboard) menyembunyikan
  ilustrasi dan kalimat pendukung agar tidak terjadi overflow.

Ilustrasi tiket tetap dibuat dengan `CustomPainter` di
`auth_visuals.dart` (tanpa aset/dependency baru).

## 13. Laporan akhir yang wajib diberikan AI

Setelah implementasi, laporkan: 1. File yang diperiksa dan file yang
diubah. 2. Properti tema, warna, font, dan komponen lama yang digunakan
kembali. 3. Penyesuaian yang dilakukan pada Login dan Register. 4.
Status integrasi login/register API dan Google Sign-In. 5. Pengujian
yang dijalankan beserta hasilnya. 6. Fitur yang belum tersedia atau
terhalang konfigurasi. 7. Konfirmasi bahwa halaman lain dan backend
tidak diubah di luar kebutuhan.
