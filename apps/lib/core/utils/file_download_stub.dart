import 'dart:typed_data';

/// Stub untuk platform yang tidak mendukung penulisan berkas.
Future<String?> downloadBinaryFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/octet-stream',
}) async =>
    null;
