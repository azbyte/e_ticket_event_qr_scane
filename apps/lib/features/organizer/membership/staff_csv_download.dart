/// Pengunduh berkas CSV daftar staf.
///
/// Implementasinya dipusatkan di `core/utils/csv_download.dart` agar web
/// (Blob + anchor) dan platform lain (fallback salin ke clipboard) hanya
/// didefinisikan sekali dan dipakai bersama fitur lain.
library;

import '../../../core/utils/csv_download.dart' as core;

/// `true` bila platform ini dapat mengunduh berkas langsung (Flutter Web).
const bool canDownloadStaffCsvFile = core.canDownloadCsvFile;

/// Memicu unduhan berkas `fileName` berisi [content] (web) atau tidak melakukan
/// apa pun pada platform lain; pemanggil memeriksa
/// [canDownloadStaffCsvFile] lebih dahulu.
void downloadStaffCsvFile({
  required String fileName,
  required String content,
}) => core.downloadCsvFile(fileName: fileName, content: content);
