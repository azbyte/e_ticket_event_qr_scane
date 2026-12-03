import 'dart:io';

import 'package:flutter/foundation.dart';

import 'app_config.dart';

/// Deteksi eksplisit apakah kode sedang berjalan di lingkungan test.
///
/// Sebelumnya setiap service dan layar menebak lingkungan test dengan
/// `WidgetsBinding.instance.runtimeType.toString().contains('Test')`.
/// Heuristik itu rapuh karena bergantung pada nama kelas internal framework
/// dan pada binding yang sudah terpasang. Terverifikasi pada proyek ini:
///
/// - Pada build AOT (`--release`), nama tipe diminifikasi menjadi
///   `minified:ln`, sehingga heuristik mengembalikan `false` walau sedang
///   berjalan di test.
/// - `WidgetsBinding.instance` melempar `FlutterError` bila binding belum
///   terpasang. Blok `catch (_) { return true; }` lama menelan galat apa pun
///   lalu menganggap "test", sehingga data demo bisa aktif pada runtime nyata.
///
/// Detektor ini memakai satu fakta lingkungan yang stabil: flag `FLUTTER_TEST`
/// pada environment **proses**, yang dipasang test runner Flutter. Flag ini
/// tidak bergantung pada nama tipe, tidak bergantung pada cara binding dibuat,
/// dan tetap terbaca di dalam `tester.runAsync()`.
///
/// Catatan penting: `bool.fromEnvironment('FLUTTER_TEST')` sengaja TIDAK
/// dipakai. Nilainya konstanta saat kompilasi dan terbukti bernilai `false` di
/// dalam test runner pada toolchain proyek ini (Dart 3.13), sehingga tidak
/// dapat diandalkan sebagai sumber deteksi.
///
/// Pada build rilis selalu `false`; test tidak pernah berjalan di sana.
class AppEnvironment {
  AppEnvironment._();

  /// Kunci environment proses yang dipasang test runner Flutter.
  static const String testProcessFlag = 'FLUTTER_TEST';

  /// Flag opsional untuk memaksa mode test, mis. pada skenario yang tidak
  /// terdeteksi otomatis (CI khusus, harness eksternal).
  ///
  /// Hanya berpengaruh pada build non-rilis.
  static const bool forceTestMode = bool.fromEnvironment('FORCE_TEST_MODE');

  /// Bernilai `false` secara konstan pada build rilis tanpa `MOCK_MODE` maupun
  /// `FORCE_TEST_MODE`, sehingga fixture demo tereliminasi saat tree-shaking.
  static const bool compileDemoFixtures =
      AppConfig.mockMode || forceTestMode || !kReleaseMode;

  /// `true` bila proses ini dijalankan oleh test runner Flutter
  /// (`flutter test` / `flutter drive`).
  ///
  /// Nilai dibaca dari environment proses sehingga tidak ikut terpengaruh
  /// minifikasi nama tipe pada build AOT.
  static bool get isTestProcess {
    if (kReleaseMode) return false;
    try {
      return Platform.environment[testProcessFlag] == 'true';
    } on Object {
      // Platform tanpa akses environment (mis. web): tidak ada test runner
      // lokal, jadi dianggap bukan test.
      return false;
    }
  }

  /// `true` bila kode berjalan di lingkungan test.
  ///
  /// Gunakan ini sebagai pengganti flag `useMockData` yang diinjeksi manual.
  static bool get isTestEnvironment {
    if (kReleaseMode) return false;
    if (forceTestMode) return true;
    return isTestProcess;
  }
}
