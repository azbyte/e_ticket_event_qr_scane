/// Implementasi non-web: belum ada cara menyimpan berkas yang terlihat
/// pengguna tanpa plugin tambahan (mis. `file_saver`/`share_plus`), jadi UI
/// memakai salin ke clipboard dan menampilkan pratinjau CSV.
library;

/// Platform ini tidak mendukung unduhan berkas langsung.
const bool canDownloadCsvFile = false;

/// Tidak melakukan apa pun; pemanggil wajib memeriksa [canDownloadCsvFile]
/// lebih dahulu.
void downloadCsvFile({required String fileName, required String content}) {}
