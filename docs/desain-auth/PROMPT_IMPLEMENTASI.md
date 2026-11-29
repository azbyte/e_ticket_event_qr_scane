# PROMPT AI VS CODE --- IMPLEMENTASI DESAIN LOGIN & REGISTER E-TICKET EVENT

Baca dan ikuti seluruh ketentuan pada file `desain.md`. Gunakan
`referensi-login-register.png` sebagai referensi visual. Tugasmu adalah
mengadaptasi tampilan halaman Login dan Register yang sudah ada pada
proyek ini agar mengikuti desain tersebut.

## Instruksi utama

Jangan langsung menulis kode sebelum memahami struktur proyek. Lakukan
audit terarah terhadap halaman autentikasi dan design system yang sudah
tersedia.

### Tahap 1 --- Audit proyek

1.  Identifikasi framework, struktur folder, entry point, routing, dan
    state management.
2.  Temukan implementasi Login dan Register yang sedang digunakan.
3.  Telusuri ThemeData/ColorScheme, warna, gradasi, font, TextTheme,
    spacing, radius, shadow, komponen input, tombol, ikon, dan helper
    responsivitas.
4.  Periksa aset logo/ilustrasi yang tersedia.
5.  Periksa service autentikasi, API, validasi, token/session handling,
    serta integrasi Google Sign-In.
6.  Identifikasi komponen dan properti yang dapat digunakan kembali.

Buat pemetaan singkat: properti/komponen proyek yang ditemukan → elemen
desain yang akan menggunakannya. Jangan membuat duplikasi jika properti
atau komponen setara sudah tersedia.

### Tahap 2 --- Implementasi UI

Implementasikan Login dan Register berdasarkan `desain.md` dan gambar
referensi: - Header gradasi hitam ke oranye, nama `E Ticket`, kalimat
pendukung berbahasa Indonesia, dan ilustrasi tiket. - Login: Email atau
Nomor HP (sesuai dukungan backend), Password, Tetap masuk jika memang
didukung, Lupa Password jika alurnya tersedia, tombol Masuk, Google, dan
tautan Daftar Sekarang. - Register: Nama Lengkap, Email, Password,
Konfirmasi Password, tombol Daftar, Google, dan tautan Masuk. - Gunakan
bahasa Indonesia. - Gunakan warna, font, token, ukuran, komponen, dan
pola UI yang sudah dimiliki proyek. Adaptasikan desain ke identitas
visual aplikasi, bukan mengganti identitas proyek. - Buat layout
responsif untuk Flutter Mobile dan Flutter Web sesuai pola proyek. -
Pastikan keyboard, scroll, ukuran layar kecil, dan layar lebar ditangani
dengan baik.

### Tahap 3 --- Pertahankan fungsi

Ini adalah pekerjaan UI/UX, bukan penulisan ulang sistem autentikasi. -
Pertahankan endpoint, kontrak request/response, model,
repository/service, state management, routing, token/session handling,
dan aturan autentikasi yang ada. - Sambungkan seluruh field dan tombol
ke fungsi yang benar-benar sudah tersedia. - Pertahankan validasi dan
error handling; tambahkan validasi konfirmasi password jika belum ada. -
Tambahkan/pertahankan loading, disabled, focus, dan error state. -
Google hanya ditampilkan jika integrasi yang benar tersedia. Jangan
membuat tombol palsu atau mengarang konfigurasi. - Jangan menambahkan
Apple Login. - Jangan mengubah database, backend, atau API untuk sekadar
memenuhi tampilan. - Jangan mengubah halaman lain atau tema global
kecuali benar-benar diperlukan dan aman.

### Tahap 4 --- Verifikasi

1.  Jalankan formatter dan analyzer/linter yang sesuai.
2.  Jalankan test autentikasi dan test UI yang relevan.
3.  Periksa tampilan mobile dan web pada beberapa ukuran layar.
4.  Pastikan tidak ada overflow, field tertutup keyboard, tombol tidak
    berfungsi, atau navigasi rusak.
5.  Perbaiki regresi yang disebabkan perubahan ini.

## Aturan kerja

-   Kerjakan langsung sampai selesai; jangan berhenti setelah audit atau
    hanya memberikan rekomendasi.
-   Jangan menebak struktur file atau nama class. Baca file aktual
    sebelum mengubahnya.
-   Ubah sesedikit mungkin file, tetapi tetap jaga pemisahan tanggung
    jawab dan kualitas kode.
-   Jangan menghapus kode/fitur yang belum terbukti tidak digunakan.
-   Jangan menambahkan dependency baru jika tidak diperlukan.
-   Jangan hardcode ulang warna/font yang sudah tersedia sebagai token
    atau properti tema.
-   Jika ada keputusan yang belum didukung proyek, pilih perilaku paling
    aman dan jelaskan dalam laporan.
-   Jika suatu fitur memang belum tersedia (misalnya lupa password atau
    Google Sign-In), jangan membuat simulasi seolah-olah berfungsi.
    Pertahankan implementasi yang valid dan laporkan keterbatasannya.

## Hasil akhir

Setelah implementasi, berikan laporan ringkas berisi: 1. Ringkasan
perubahan. 2. File yang diubah. 3. Properti warna, font, tema, dan
komponen lama yang digunakan kembali. 4. Konfirmasi fungsi Login,
Register, navigasi, dan Google Sign-In. 5. Perintah pengujian yang
dijalankan dan hasilnya. 6. Kendala atau konfigurasi manual yang masih
diperlukan. 7. Konfirmasi bahwa backend, database, dan halaman lain
tidak berubah di luar kebutuhan.

Mulai dengan membaca `desain.md` dan memeriksa struktur proyek, lalu
lanjutkan implementasi sampai verifikasi selesai.
