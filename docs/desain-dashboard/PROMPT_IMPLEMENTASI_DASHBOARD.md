# PROMPT IMPLEMENTASI — REDESAIN VISUAL DASHBOARD E-TICKET EVENT

Baca seluruh isi `desain_dashboard.md` dan gunakan `referensi-dashboard.png` sebagai acuan visual. Sempurnakan tampilan Dashboard Penyelenggara yang sudah ada, terutama kartu acara dan tombol Tambah Acara.

## 1. Audit sebelum coding
1. Periksa struktur proyek dan framework.
2. Temukan widget Dashboard, kartu acara, tombol Tambah Acara, app bar, dan bottom navigation.
3. Audit ThemeData, ColorScheme, warna, gradasi, font, TextTheme, radius, spacing, shadow, ikon, dan komponen yang tersedia.
4. Periksa asset tiket/logo dan helper responsivitas.
5. Telusuri callback, route, state, dan sumber data untuk refresh, notifikasi, Lihat semua, Kelola, Tambah Acara, Scan QR, dan Profil.
6. Petakan komponen/properti lama yang akan digunakan kembali.

Jangan membuat token, widget, atau helper duplikat. Jangan menebak warna/font.

## 2. Implementasi visual
Ikuti `desain_dashboard.md`:
- Rapikan app bar, sapaan, dan heading Event Milik Saya.
- Pertahankan kartu acara dan seluruh informasi.
- Perbaiki header kartu dengan gradasi hitam-oranye, badge kategori, badge mode acara, dan ilustrasi tiket.
- Rapikan nama acara, status publikasi, tanggal, lokasi, jumlah tiket, jumlah peserta, dan tombol Kelola.
- Pertahankan bottom navigation Dashboard, Scan QR, dan Profil.

### Prioritas: tombol Tambah Acara
Ubah menjadi Extended FAB:
- Bentuk pill.
- Ikon plus di kiri.
- Label `Tambah Acara`.
- Gradasi hitam-oranye sesuai properti proyek.
- Teks/ikon kontras.
- Shadow halus dan feedback tap ringan.

Posisikan di kanan bawah, di atas bottom navigation, tanpa menutupi kartu, informasi, atau tombol Kelola. Tambahkan ruang bawah pada daftar agar item terakhir tetap dapat dilihat. Perhitungkan safe area dan tinggi bottom navigation. Pertahankan callback, route, permission, dan alur tambah acara.

## 3. Responsivitas
Jangan gunakan ukuran tetap dari satu screenshot. Gunakan MediaQuery, LayoutBuilder, SafeArea, Flexible, ConstrainedBox, scroll view, atau pola responsif proyek.

Uji HP kecil, HP besar, tablet, dan Flutter Web. Pastikan tidak ada overflow horizontal; badge/tombol tidak bertabrakan; FAB tidak menutupi konten; bottom navigation tidak menutupi daftar; lebar konten web dibatasi wajar; dan scrolling nyaman.

## 4. Batasan
- Jangan menambah fitur atau data dummy.
- Jangan menghapus informasi acara.
- Jangan mengubah API, backend, database, model, atau kontrak data.
- Jangan mengubah logika jumlah tiket/peserta, status, atau hak akses.
- Jangan mengubah navigasi/fungsi yang sudah berjalan.
- Jangan mengubah tema global sehingga halaman lain terdampak.
- Jangan menambah dependency jika tidak diperlukan.
- Jangan menghapus kode sebelum terbukti tidak digunakan.

## 5. Verifikasi
Jalankan formatter, analyzer/linter, dan test relevan. Periksa beberapa ukuran layar. Perbaiki regresi akibat perubahan.

## 6. Laporan akhir
Laporkan file yang diubah, properti/komponen yang digunakan kembali, perubahan visual, penanganan posisi FAB dan bottom navigation, ukuran layar yang diuji, hasil analyzer/test, dan konfirmasi semua fungsi tetap berjalan.

Kerjakan langsung sampai selesai. Jangan berhenti pada analisis atau hanya memberikan saran.
