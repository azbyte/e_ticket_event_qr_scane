/// Implementasi Flutter Web: mengunduh CSV sebagai berkas lewat Blob browser.
library;

import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Flutter Web dapat mengunduh berkas CSV secara langsung.
const bool canDownloadCsvFile = true;

/// Memicu unduhan berkas `fileName` berisi [content] di browser.
///
/// BOM UTF-8 yang sudah ada pada [content] dipertahankan agar Excel membaca
/// karakter non-ASCII dengan benar.
void downloadCsvFile({required String fileName, required String content}) {
  final blob = web.Blob(
    <JSAny>[content.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
}
