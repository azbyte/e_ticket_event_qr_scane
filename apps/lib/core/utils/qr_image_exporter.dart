import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'file_download.dart';

/// Utilitas untuk merender kode QR menjadi gambar PNG berlatar putih dan mengunduhnya.
class QrImageExporter {
  QrImageExporter._();

  /// Merender [data] menjadi byte PNG dengan quiet zone putih agar mudah dipindai.
  static Future<Uint8List> renderPngBytes(
    String data, {
    int size = 600,
    int quietZone = 48,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final totalSize = size.toDouble();

    // Latar putih penuh agar QR tetap terbaca di mode gelap maupun terang.
    final bgPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(0, 0, totalSize, totalSize), bgPaint);

    final qrSide = (size - quietZone * 2).toDouble();
    final painter = QrPainter(
      data: data.trim(),
      version: QrVersions.auto,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
      gapless: true,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Color(0xFF000000),
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Color(0xFF000000),
      ),
    );

    canvas.save();
    canvas.translate(quietZone.toDouble(), quietZone.toDouble());
    painter.paint(canvas, Size(qrSide, qrSide));
    canvas.restore();

    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw StateError('Gagal mengonversi gambar QR menjadi PNG.');
    }
    return byteData.buffer.asUint8List();
  }

  /// Membuat nama berkas PNG yang aman dari judul event.
  static String buildFileName(String eventTitle) {
    final slug = eventTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return 'qr-pendaftaran-${slug.isEmpty ? 'event' : slug}.png';
  }

  /// Merender dan mengunduh gambar QR untuk [data] dengan nama berkas [fileName].
  static Future<String?> downloadQrPng({
    required String data,
    required String fileName,
  }) async {
    final bytes = await renderPngBytes(data);
    return downloadBinaryFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: 'image/png',
    );
  }
}
