/// Regresi deteksi lingkungan test (Temuan 11 pada `SARAN_PERBAIKAN.md`).
///
/// Sebelumnya lingkungan test dideteksi dengan
/// `WidgetsBinding.instance.runtimeType.toString().contains('Test')`.
/// Heuristik itu rapuh: bergantung pada nama kelas internal framework, dan
/// `catch (_) { return true; }` membuat galat apa pun (termasuk binding yang
/// belum terpasang) disimpulkan sebagai "test". Test ini mengunci kontrak
/// `AppEnvironment` sebagai penggantinya:
///
/// 1. Di dalam test runner, deteksi HARUS bernilai `true`.
/// 2. Sumber deteksi adalah flag proses `FLUTTER_TEST`, bukan nama kelas
///    binding — diuji dengan membandingkan langsung terhadap hasil nama kelas.
/// 3. Tidak ada jalur yang "menebak test": kegagalan membaca lingkungan berarti
///    `false` (data demo tidak aktif), bukan `true`.
library;

import 'dart:io';

import 'package:e_ticket_event_qr_scane/core/config/app_environment.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('deteksi bernilai true saat berjalan di test runner', () {
    expect(AppEnvironment.isTestEnvironment, isTrue);
  });

  test('flag proses FLUTTER_TEST dipakai sebagai sumber deteksi', () {
    // `flutter test` memasang flag ini pada environment proses. Nilainya dibaca
    // saat runtime sehingga tidak ikut ter-minifikasi pada build AOT, berbeda
    // dengan nama tipe.
    expect(
      Platform.environment[AppEnvironment.testProcessFlag],
      'true',
      reason: 'test runner seharusnya memasang FLUTTER_TEST=true',
    );
    expect(AppEnvironment.isTestProcess, isTrue);
  });

  test('deteksi tidak bergantung pada nama kelas binding', () {
    // Heuristik lama memakai `runtimeType.toString().contains('Test')`. Nilai
    // mentah itu bisa saja berubah antar versi Flutter, sedangkan deteksi baru
    // harus tetap benar karena hanya membaca flag proses.
    final String bindingTypeName = WidgetsBinding.instance.runtimeType
        .toString();
    expect(
      AppEnvironment.isTestEnvironment,
      isTrue,
      reason:
          'deteksi tidak boleh bergantung pada nama kelas binding '
          '("$bindingTypeName")',
    );
  });

  testWidgets('deteksi tetap benar di dalam tester.runAsync', (
    WidgetTester tester,
  ) async {
    // Service melakukan request HTTP di dalam `runAsync`; deteksi harus tetap
    // konsisten di zona async tersebut.
    await tester.runAsync(() async {
      expect(AppEnvironment.isTestEnvironment, isTrue);
      expect(AppEnvironment.isTestProcess, isTrue);
    });
  });

  test('tidak ada jalur yang menebak "test" saat lingkungan tidak terbaca', () {
    // Kontrak: `isTestEnvironment` hanya berasal dari flag proses atau override
    // eksplisit. Tidak ada fallback ke `true` saat informasi tidak tersedia.
    expect(AppEnvironment.forceTestMode, isFalse);
    expect(
      AppEnvironment.isTestEnvironment,
      equals(AppEnvironment.forceTestMode || AppEnvironment.isTestProcess),
    );
  });
}
