/// Pengunduh berkas CSV lintas platform.
///
/// Pada Flutter Web berkas benar-benar diunduh lewat Blob + anchor browser.
/// Platform lain belum memiliki penulis berkas tanpa plugin tambahan, sehingga
/// [canDownloadCsvFile] bernilai `false` dan UI menawarkan aksi alternatif
/// (menyalin isi CSV ke clipboard).
library;

export 'csv_download_stub.dart'
    if (dart.library.js_interop) 'csv_download_web.dart';
