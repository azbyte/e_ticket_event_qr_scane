import 'dart:io';
import 'dart:typed_data';

/// Implementasi IO (Android/Desktop): menyimpan berkas biner ke folder Downloads
/// atau direktori temporer bila akses Downloads dibatasi.
Future<String?> downloadBinaryFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/octet-stream',
}) async {
  final candidates = <Directory>[
    if (Platform.isAndroid) Directory('/storage/emulated/0/Download'),
    if (Platform.isWindows && Platform.environment['USERPROFILE'] != null)
      Directory('${Platform.environment['USERPROFILE']}\\Downloads'),
    if ((Platform.isMacOS || Platform.isLinux) &&
        Platform.environment['HOME'] != null)
      Directory('${Platform.environment['HOME']}/Downloads'),
    Directory.systemTemp,
  ];

  for (final dir in candidates) {
    try {
      if (!await dir.exists()) continue;
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on FileSystemException {
      continue;
    }
  }
  return null;
}
