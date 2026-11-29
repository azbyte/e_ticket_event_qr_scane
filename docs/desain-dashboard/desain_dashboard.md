# DESAIN_DASHBOARD.MD — Dashboard Penyelenggara E-Ticket Event

## 1. Tujuan
Dokumen ini menjadi acuan penyempurnaan visual Dashboard Penyelenggara berdasarkan screenshot dashboard saat ini dan `referensi-dashboard.png`.

Fokus pekerjaan adalah UI/UX dan responsivitas, bukan penambahan fitur atau perubahan alur bisnis. Pertahankan struktur dan kemampuan dashboard yang sudah ada. Perubahan difokuskan pada presentasi visual, tata letak, ukuran, spacing, hierarki informasi, dan interaksi visual.

## 2. Arah desain
**Gaya:** Modern Event Management, mobile-first, bersih, profesional, dengan identitas hitam–oranye.

- Latar halaman putih atau surface terang sesuai tema proyek.
- Gradasi hitam pekat ke oranye pada elemen identitas, terutama header dan area visual kartu acara.
- Teks utama gelap dan mudah dibaca.
- Aksen oranye untuk tindakan utama dan tautan.
- Status publikasi memakai warna status yang sudah digunakan proyek.
- Sudut komponen membulat secara konsisten.
- Shadow halus, tidak berlebihan.
- Hindari statistik, grafik, atau card baru yang tidak diperlukan.

Gambar referensi adalah acuan komposisi, bukan ukuran piksel yang harus ditiru persis.

## 3. Manfaatkan design system proyek
Sebelum coding, audit ThemeData, ColorScheme, warna, gradasi, font, TextTheme, komponen tombol/card/badge/ikon/app bar/bottom navigation, radius, spacing, shadow, helper responsivitas, serta asset logo/ilustrasi tiket.

Gunakan kembali properti dan komponen yang sudah tersedia. Jangan membuat token warna, font, widget, atau helper duplikat. Jangan menebak kode warna baru atau mengganti font global.

## 4. Struktur dashboard yang dipertahankan
Pertahankan:
1. App bar dengan judul Dashboard, refresh, dan notifikasi.
2. Sapaan pengguna dan deskripsi singkat.
3. Bagian `Event Milik Saya` dan tautan `Lihat semua`.
4. Daftar kartu acara.
5. Informasi kategori, mode acara, nama acara, status publikasi, tanggal, lokasi, jumlah tiket, jumlah peserta, dan tindakan `Kelola`.
6. Tombol `Tambah Acara`.
7. Bottom navigation: Dashboard, Scan QR, dan Profil.

Jangan menghapus atau mengubah fungsi elemen tersebut.

## 5. App bar
- Pertahankan judul Dashboard di tengah jika itu pola saat ini.
- Rapikan ukuran dan alignment ikon refresh serta notifikasi.
- Badge notifikasi jelas tetapi tidak terlalu besar.
- Area sentuh ikon cukup nyaman.
- Pertahankan fungsi refresh dan notifikasi.
- Hindari tinggi app bar berlebihan.

## 6. Header sapaan
Tampilkan sapaan pengguna, misalnya `Halo, {nama}`, dan deskripsi `Kelola event, tiket, dan check-in dari satu tempat.`

- Nama pengguna menjadi fokus.
- Deskripsi menjadi teks sekunder dengan kontras memadai.
- Perbaiki jarak vertikal antara app bar, sapaan, deskripsi, dan bagian Event Milik Saya.
- Aksen gradasi hitam-oranye dan ilustrasi tiket boleh digunakan jika sesuai pola desain, tetapi jangan mengurangi keterbacaan.
- Jangan menambahkan data pengguna atau teks yang tidak tersedia.

## 7. Bagian Event Milik Saya
- Pertahankan judul dan tautan `Lihat semua` beserta navigasinya.
- Rapikan alignment dalam satu baris.
- Jaga jarak konsisten antara heading dan kartu pertama.
- Ukuran teks harus terbaca pada layar kecil.

## 8. Kartu acara
Kartu acara adalah konten utama. Pertahankan seluruh informasi dan perilakunya.

### Header kartu
- Gunakan gradasi hitam ke oranye sesuai design system.
- Badge kategori di kiri atas.
- Badge mode acara seperti Offline di kanan atas.
- Ilustrasi/ikon tiket di area tengah.
- Prioritaskan aset lokal yang sudah tersedia.
- Jangan membuat header terlalu tinggi.
- Pastikan badge tidak bertabrakan dengan ilustrasi.

### Isi kartu
Susun dengan hierarki jelas:
- Nama acara sebagai teks utama.
- Status publikasi sebagai badge sekunder.
- Tanggal dan lokasi dengan ikon konsisten.
- Jumlah tiket dan peserta sebagai informasi ringkas.
- Tombol `Kelola` sebagai tindakan kartu.

Nama acara harus mudah ditemukan. Status publikasi tidak boleh mengalahkan nama acara. Gunakan aksen oranye secukupnya. Hindari teks terlalu kecil/rapat. Pada layar sempit, susun ulang baris secara adaptif tanpa menghilangkan informasi. Pertahankan data asli backend.

### Bentuk
- Radius konsisten dengan komponen proyek.
- Border atau shadow tipis.
- Jarak antar kartu konsisten.
- Hindari shadow gelap dan tebal.

## 9. Tombol Tambah Acara — prioritas utama
Ubah tampilan menjadi **Extended Floating Action Button (Extended FAB)**:
- Bentuk pill/rounded penuh.
- Ikon plus di sebelah kiri.
- Label `Tambah Acara`.
- Teks dan ikon kontras.
- Latar gradasi hitam ke oranye atau warna utama proyek.
- Shadow lembut.
- Tinggi/padding mengikuti skala proyek; kisaran 52–56 dp hanya jika sesuai.
- Feedback visual ringan saat ditekan.

### Posisi
- Pilihan utama: kanan bawah, tepat di atas bottom navigation.
- Tombol tidak boleh menutupi informasi kartu atau tombol `Kelola`.
- Tambahkan ruang bawah pada list/scroll area agar item terakhir tetap dapat dilihat sepenuhnya.
- Perhitungkan tinggi bottom navigation dan safe area.
- Pastikan FAB tidak mengganggu saat keyboard atau overlay tampil.
- Jika FAB tidak dapat diposisikan aman, pertimbangkan tombol inline dekat heading `Event Milik Saya`, tanpa mengubah fungsi. Pilihan utama tetap Extended FAB.

Pertahankan callback, route, permission, dan alur pembuatan acara.

## 10. Bottom navigation
Pertahankan Dashboard, Scan QR, dan Profil.
- Pertahankan tema gelap jika itu identitas komponen saat ini.
- Gunakan aksen oranye untuk tab aktif.
- Rapikan ukuran ikon, label, dan jarak.
- Indikator aktif jelas tetapi tidak berlebihan.
- Label tidak boleh terpotong.
- Perhitungkan SafeArea bawah.
- Jangan mengubah route, navigasi, atau hak akses.

## 11. Responsivitas
Jangan memakai ukuran tetap berdasarkan satu screenshot. Gunakan pendekatan Flutter yang sudah dipakai proyek seperti MediaQuery, LayoutBuilder, SafeArea, Flexible/Expanded, scroll view, Sliver, dan ConstrainedBox sesuai kebutuhan.

**Ponsel kecil:** tidak ada overflow horizontal; badge dan tombol tidak bertabrakan; nama acara dapat membungkus; FAB tidak menutupi konten; bottom navigation terbaca.

**Ponsel besar:** gunakan ruang proporsional, jangan membesarkan semua elemen secara berlebihan.

**Tablet/Web:** batasi lebar konten utama secara wajar; pertahankan hierarki visual; gunakan breakpoint proyek; jangan membuat konten menjadi kumpulan kartu kecil di tengah layar tanpa alasan.

Pastikan scrolling lancar dan tidak ada elemen tertutup bottom navigation atau FAB.

## 12. Interaksi visual
Boleh menambahkan feedback tap, state pressed/focus, ripple, transisi ringan, dan animasi kecil pada FAB. Jangan menambahkan interaksi yang mengubah alur bisnis.

## 13. Batasan
Jangan:
- Menambah fitur dashboard baru atau data dummy.
- Menghapus informasi acara.
- Mengubah fungsi refresh, notifikasi, Lihat semua, Kelola, Tambah Acara, Scan QR, atau Profil.
- Mengubah API, backend, database, model, kontrak data, perhitungan, status, atau hak akses.
- Mengubah tema global sehingga halaman lain terdampak.
- Menghapus file/komponen sebelum terbukti tidak digunakan.
- Menambah dependency jika tidak diperlukan.

## 14. Kriteria penerimaan
- [ ] Semua fitur dan informasi dashboard tetap ada.
- [ ] Warna/font memanfaatkan design system proyek.
- [ ] Identitas hitam-oranye konsisten.
- [ ] App bar, sapaan, dan heading rapi.
- [ ] Kartu acara mudah dibaca dan proporsional.
- [ ] Badge tidak bertabrakan.
- [ ] Tombol Tambah Acara menjadi Extended FAB yang rapi.
- [ ] FAB tidak menutupi konten saat scroll.
- [ ] Bottom navigation tetap berfungsi dan tidak menutupi konten.
- [ ] Responsif pada HP kecil/besar, tablet, dan web.
- [ ] Tidak ada overflow atau clipping.
- [ ] Tidak ada perubahan backend/fitur di luar kebutuhan.
- [ ] Analyzer dan test relevan berhasil.

## 15. Laporan akhir
Laporkan file yang diperiksa/diubah, komponen dan token design system yang digunakan, perubahan visual, cara responsivitas diuji, hasil analyzer/test, konfirmasi fungsi tetap dipertahankan, dan kendala yang tersisa.
