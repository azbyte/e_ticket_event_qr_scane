/// Regresi sistem animasi navigasi.
///
/// Memastikan transisi baru terpasang konsisten, durasinya sesuai target
/// (240–300 ms), dan tidak mengubah mekanisme navigasi (route, guard, hasil
/// route, serta state halaman) yang sudah berjalan.
library;

import 'package:e_ticket_event_qr_scane/app_router.dart';
import 'package:e_ticket_event_qr_scane/core/navigation/app_dialogs.dart';
import 'package:e_ticket_event_qr_scane/core/navigation/app_motion.dart';
import 'package:e_ticket_event_qr_scane/core/navigation/app_page_transitions.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/tabs/admin_tab_controller.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Token animasi', () {
    test('durasi berada pada rentang target desain', () {
      // Halaman 250–350 ms, tab 250–300 ms, dialog 180–250 ms.
      expect(AppMotion.pageForward.inMilliseconds, inInclusiveRange(250, 350));
      expect(AppMotion.pageReverse.inMilliseconds, inInclusiveRange(180, 350));
      expect(AppMotion.tabSwitch.inMilliseconds, inInclusiveRange(250, 300));
      expect(AppMotion.dialog.inMilliseconds, inInclusiveRange(180, 250));
      expect(
        AppMotion.indexedTabFade.inMilliseconds,
        inInclusiveRange(150, 250),
      );
    });

    test('jarak geser halaman kecil agar tidak terasa seperti presentasi', () {
      expect(AppMotion.pageSlideOffset, lessThanOrEqualTo(0.1));
      expect(AppMotion.pageExitSlideOffset, lessThanOrEqualTo(0.05));
      expect(AppMotion.tabSlideOffset, lessThanOrEqualTo(0.03));
    });
  });

  group('Transisi halaman', () {
    test('tema memasang builder aplikasi untuk Android', () {
      final builders = AppTheme.lightTheme.pageTransitionsTheme.builders;
      expect(
        builders[TargetPlatform.android],
        isA<AppPageTransitionsBuilder>(),
      );
      // iOS tetap memakai Cupertino agar gestur geser-untuk-kembali tersedia.
      expect(
        builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
    });

    test('route tab tidak menganimasikan seluruh halaman', () {
      final route = appTabRoute<void>(
        settings: const RouteSettings(name: AppRoutes.organizerScan),
        builder: (_) => const SizedBox.shrink(),
      );
      // Transisi level halaman membungkus Scaffold beserta bottom navigation,
      // sehingga bidang hitam navigasi ikut bergeser/memudar. Karena itu route
      // tab tidak dianimasikan; konten tab memudar masuk lewat OrganizerShell
      // dengan durasi `AppMotion.tabSwitch`.
      expect(route.transitionDuration, Duration.zero);
      expect(route.reverseTransitionDuration, Duration.zero);
    });
  });

  group('Router', () {
    test('route tab Organizer tidak menggeser seluruh halaman', () {
      for (final path in <String>[
        AppRoutes.organizerDashboard,
        AppRoutes.organizerScan,
        AppRoutes.organizerProfile,
      ]) {
        final route = AppRouter.generateRoute(RouteSettings(name: path));
        expect(route, isA<PageRouteBuilder<void>>(), reason: path);
        expect(
          (route as PageRoute<void>).transitionDuration,
          Duration.zero,
          reason: path,
        );
      }
    });

    test('route detail event tetap memakai MaterialPageRoute', () {
      final route = AppRouter.generateRoute(
        const RouteSettings(name: '/organizer/events/evt-1'),
      );
      // Animasi berasal dari tema (PageTransitionsTheme), sehingga tipe route
      // dan nilai kembaliannya tidak berubah dan pemanggil lama tetap kompatibel.
      expect(route, isA<MaterialPageRoute<void>>());
      // Durasi transisi diambil dari builder tema, bukan dari route yang belum
      // terpasang pada Navigator (transitionDuration butuh BuildContext).
      const builder = AppPageTransitionsBuilder();
      expect(builder.transitionDuration, AppMotion.pageForward);
      expect(builder.reverseTransitionDuration, AppMotion.pageReverse);
    });
  });

  group('Dialog', () {
    testWidgets('muncul dengan fade + scale ringan dan dapat ditutup', (
      tester,
    ) async {
      String? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    result = await showAppDialog<String>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Hapus?'),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop('ya'),
                            child: const Text('Ya'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      // Skala transisi ringan: tidak pernah mengecil di bawah 0.9. Finder
      // dibatasi pada ScaleTransition yang membungkus dialog agar tidak
      // mengambil animasi lain (mis. ripple tombol).
      final dialogScale = find.ancestor(
        of: find.byType(AlertDialog),
        matching: find.byType(ScaleTransition),
      );
      expect(dialogScale, findsWidgets);
      for (final scale in tester.widgetList<ScaleTransition>(dialogScale)) {
        expect(scale.scale.value, greaterThan(0.9));
        expect(scale.scale.value, lessThanOrEqualTo(1.0));
      }

      await tester.pumpAndSettle();
      expect(find.text('Hapus?'), findsOneWidget);

      await tester.tap(find.text('Ya'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus?'), findsNothing);
      expect(result, 'ya');
    });

    testWidgets('barrierDismissible diteruskan apa adanya', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showAppDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => const AlertDialog(title: Text('Wajib')),
                  ),
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(find.text('Wajib'), findsOneWidget);

      // Mengetuk barrier tidak menutup dialog karena barrierDismissible=false.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Wajib'), findsOneWidget);
    });

    testWidgets('dialog dan bottom sheet memakai efek blur serta barrier kontras', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  ElevatedButton(
                    onPressed: () => showAppDialog<void>(
                      context: context,
                      builder: (_) => const AlertDialog(title: Text('PopDialog')),
                    ),
                    child: const Text('BukaDialog'),
                  ),
                  ElevatedButton(
                    onPressed: () => showAppBottomSheet<void>(
                      context: context,
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('PopSheet'),
                      ),
                    ),
                    child: const Text('BukaSheet'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('BukaDialog'));
      await tester.pumpAndSettle();
      expect(find.text('PopDialog'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.text('BukaSheet'));
      await tester.pumpAndSettle();
      expect(find.text('PopSheet'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('PopSheet'), findsNothing);
    });
  });

  group('Tab Admin', () {
    testWidgets('pergantian tab mempertahankan state halaman', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AdminTabController(
            customScreens: <Widget>[_StatefulCounter(), _StatefulCounter()],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Naikkan nilai pada tab pertama.
      await tester.tap(find.text('Tambah').first);
      await tester.pumpAndSettle();
      expect(find.text('Nilai: 1'), findsOneWidget);

      // Pindah tab lalu kembali: nilai harus tetap 1 (IndexedStack bertahan).
      await tester.tap(find.byIcon(Icons.approval_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.admin_panel_settings_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Nilai: 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

/// Halaman uji dengan state internal untuk memverifikasi state tab bertahan.
class _StatefulCounter extends StatefulWidget {
  const _StatefulCounter();

  @override
  State<_StatefulCounter> createState() => _StatefulCounterState();
}

class _StatefulCounterState extends State<_StatefulCounter> {
  int _value = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text('Nilai: $_value'),
          ElevatedButton(
            onPressed: () => setState(() => _value++),
            child: const Text('Tambah'),
          ),
        ],
      ),
    ),
  );
}
