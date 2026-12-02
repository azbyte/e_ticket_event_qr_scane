/// Pengujian komponen skeleton loading bersama.
///
/// Memastikan tiga hal yang mudah rusak saat komponen diubah:
/// 1. skeleton tampil sebagai placeholder dan **tidak** memakai spinner;
/// 2. animasi shimmer berhenti ketika pengguna meminta *reduced motion*;
/// 3. warna skeleton mengikuti palet Light Mode dan Dark Mode.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_palette.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/core/widgets/skeleton/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Membungkus skeleton dengan `MaterialApp` + tema tertentu.
Widget _host(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    theme: AppTheme.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('SkeletonBlock', () {
    testWidgets('menampilkan placeholder tanpa CircularProgressIndicator', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const SkeletonBlock(
            label: 'Memuat data',
            child: Column(
              children: <Widget>[
                SkeletonLine(width: 120),
                SizedBox(height: 8),
                SkeletonEventCard(),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(SkeletonLine), findsWidgets);
      expect(find.byType(SkeletonEventCard), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('mengumumkan label hanya bila announce aktif', (tester) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: <Widget>[
              SkeletonBlock(
                label: 'Memuat daftar event',
                child: SkeletonLine(),
              ),
              SkeletonBlock(
                label: 'Kelompok kedua',
                announce: false,
                child: SkeletonLine(),
              ),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Memuat daftar event'), findsOneWidget);
      expect(find.bySemanticsLabel('Kelompok kedua'), findsNothing);
      semantics.dispose();
    });

    testWidgets('berhenti beranimasi saat reduced motion aktif', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const SkeletonBlock(child: SkeletonLine(width: 80)),
          disableAnimations: true,
        ),
      );

      // Tanpa animasi berulang, `pumpAndSettle` harus selesai (tidak timeout).
      await tester.pumpAndSettle();
      expect(find.byType(ShaderMask), findsNothing);
      expect(find.byType(SkeletonLine), findsOneWidget);
    });

    testWidgets('memakai ShaderMask saat animasi aktif', (tester) async {
      await tester.pumpWidget(
        _host(const SkeletonBlock(child: SkeletonLine(width: 80))),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(ShaderMask), findsOneWidget);
    });
  });

  group('Token warna skeleton', () {
    test('Light Mode memakai permukaan redup sebagai warna dasar', () {
      AppTheme.applyPalette(AppPalette.light);
      expect(AppTheme.skeletonBase, AppPalette.light.surfaceMuted);

      // Sapuan harus benar-benar mengubah warna dasar, tetapi tetap halus
      // (selisih luminansi kecil agar tidak menyilaukan).
      final shimmer = AppTheme.skeletonShimmer;
      expect(shimmer, isNot(equals(AppTheme.skeletonBase)));
      expect(
        shimmer.computeLuminance(),
        greaterThan(AppTheme.skeletonBase.computeLuminance()),
      );
    });

    test('kilau transparan sehingga permukaan kartu putih tidak berubah', () {
      AppTheme.applyPalette(AppPalette.light);
      // Di atas kartu putih, sapuan putih transparan tidak mengubah warna.
      expect(
        Color.alphaBlend(AppTheme.skeletonHighlight, AppPalette.light.surface),
        AppPalette.light.surface,
      );
    });

    test('Dark Mode memakai kilau yang lebih redup daripada Light Mode', () {
      AppTheme.applyPalette(AppPalette.dark);
      final darkBase = AppTheme.skeletonBase;
      final darkShimmer = AppTheme.skeletonShimmer;
      expect(darkBase, AppPalette.dark.surfaceMuted);
      expect(darkShimmer, isNot(equals(darkBase)));

      // Kilau Mode Gelap harus lebih gelap dari kilau Mode Terang agar tidak
      // menyilaukan di kanvas gelap.
      AppTheme.applyPalette(AppPalette.light);
      expect(
        darkShimmer.computeLuminance(),
        lessThan(AppTheme.skeletonShimmer.computeLuminance()),
      );

      // Kembalikan palet awal agar pengujian lain tidak terpengaruh.
      AppTheme.applyPalette(AppPalette.light);
    });
  });
}
