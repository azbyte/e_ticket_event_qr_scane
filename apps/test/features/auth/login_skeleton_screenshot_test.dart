/// Menghasilkan tangkapan layar (PNG) state skeleton dan state login asli.
///
/// Berkas ditulis ke `build/screenshots/` (di luar git) agar dapat diperiksa
/// berdampingan secara visual: komposisi, posisi, dan ukuran tiap komponen
/// harus sama; yang berbeda hanya isi (teks → blok placeholder).
///
/// Catatan batas: pengujian widget memakai font uji Flutter, bukan Roboto
/// perangkat. Karena itu tangkapan ini memverifikasi **tata letak dan
/// komposisi**, bukan bentuk glyph. Verifikasi posisi/ukuran yang presisi
/// dilakukan oleh `login_skeleton_geometry_test.dart`.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:e_ticket_event_qr_scane/core/theme/app_palette.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/auth/screens/login_screen.dart';
import 'package:e_ticket_event_qr_scane/features/auth/widgets/auth_skeleton.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {}

/// Key pembungkus yang diubah menjadi gambar.
const Key _captureKey = Key('capture-boundary');

Future<void> _capture(
  WidgetTester tester, {
  required Widget home,
  required String fileName,
  required AppPalette palette,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  // Palet aktif harus disetel sebelum tema dibangun.
  AppTheme.applyPalette(palette);

  await tester.pumpWidget(
    RepaintBoundary(
      key: _captureKey,
      child: ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(_FakeAuthService()),
        child: MaterialApp(theme: AppTheme.theme, home: home),
      ),
    ),
  );
  // Selesaikan animasi masuk (320 ms). Skeleton memakai shimmer berulang
  // sehingga tidak boleh memakai `pumpAndSettle`.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));

  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  late final Uint8List png;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    png = data!.buffer.asUint8List();
    image.dispose();
  });

  final dir = Directory('build/screenshots');
  if (!dir.existsSync()) dir.createSync(recursive: true);
  File('${dir.path}/$fileName').writeAsBytesSync(png);

  AppTheme.applyPalette(AppPalette.light);
}

void main() {
  testWidgets('tangkap skeleton dan login asli (light & dark)', (tester) async {
    for (final entry in <String, AppPalette>{
      'light': AppPalette.light,
      'dark': AppPalette.dark,
    }.entries) {
      await _capture(
        tester,
        home: const LoginSkeleton(),
        fileName: 'login_skeleton_${entry.key}.png',
        palette: entry.value,
      );
      await _capture(
        tester,
        home: const LoginScreen(),
        fileName: 'login_loaded_${entry.key}.png',
        palette: entry.value,
      );
    }

    final files =
        Directory('build/screenshots')
            .listSync()
            .whereType<File>()
            .map((file) => file.uri.pathSegments.last)
            .toList()
          ..sort();
    debugPrint('SCREENSHOTS: ${files.join(', ')}');
    expect(files.length, 4);
  });
}
