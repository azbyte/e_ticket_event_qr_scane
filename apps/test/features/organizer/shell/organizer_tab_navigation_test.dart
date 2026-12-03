/// Regresi perpindahan tab Organizer pada aplikasi nyata.
///
/// Menguji alur yang diminta: Dashboard → Scan QR → Profil → Dashboard, serta
/// memastikan tab memakai route bernama yang sama (guard & hak akses utuh) dan
/// halaman Scan QR tidak membuka kamera sebelum pengguna memilih event.
library;

import 'package:e_ticket_event_qr_scane/app.dart';
import 'package:e_ticket_event_qr_scane/app_router.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/operations/organizer_scan_screen.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/screens/organizer_dashboard_screen.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/screens/organizer_profile_screen.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/shell/organizer_page_background.dart';
import 'package:e_ticket_event_qr_scane/models/event/event_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/features/scanner/widgets/camera_scanner_view.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_contract.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_repository.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_shell/organizer_shell_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'user-organizer-1',
    'name': 'Rina',
    'email': 'rina@example.com',
    'username': 'rina',
    'role': 'organizer',
  };

  @override
  Future<void> logout() async {}
}

class _EmptyRepository implements OrganizerEventRepository {
  @override
  Future<List<EventModel>> listEvents({
    required String ownerId,
    String search = '',
    OrganizerEventFilter filter = OrganizerEventFilter.all,
  }) async => const <EventModel>[];

  @override
  Future<Map<String, OrganizerEventSummary>> eventSummaries({
    required String ownerId,
  }) async => const <String, OrganizerEventSummary>{};

  @override
  Future<OrganizerOverview> overview({required String ownerId}) async =>
      const OrganizerOverview();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Mencatat nama route yang dibuka agar alur navigasi dapat diverifikasi.
class _RouteLog extends NavigatorObserver {
  final List<String?> pushed = <String?>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route.settings.name);
    super.didPush(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    pushed.add(newRoute?.settings.name);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

/// Menunggu beberapa frame tanpa `pumpAndSettle`.
///
/// Layar daftar event menampilkan indikator loading beranimasi selama data
/// dimuat, sehingga `pumpAndSettle` tidak selalu selesai. Pengujian ini hanya
/// memerlukan transisi navigasi (maks 280 ms) selesai.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<_RouteLog> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(420, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final observer = _RouteLog();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
        ),
        // Tab Profil memuat kontrol tema sehingga state tema perlu tersedia.
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        navigatorObservers: <NavigatorObserver>[observer],
        // Peta route statis produksi dipakai apa adanya (kecuali `'/'` yang
        // tidak boleh ada bersamaan dengan `home:`). Entri di peta ini
        // mengalahkan `onGenerateRoute` karena `WidgetsApp` memeriksanya lebih
        // dulu, sehingga pengujian ikut menjaga agar tab Organizer tidak
        // pernah terdaftar di sana.
        routes: Map<String, WidgetBuilder>.from(MyApp.buildStaticRoutes())
          ..remove(AppRoutes.initial),
        onGenerateRoute: AppRouter.generateRoute,
        home: OrganizerDashboardScreen(
          dashboardService: OrganizerShellService.forRepository(
            _EmptyRepository(),
          ),
        ),
      ),
    ),
  );
  await _settle(tester);
  return observer;
}

void main() {
  testWidgets('Dashboard → Scan QR → Profil → Dashboard tetap berjalan', (
    tester,
  ) async {
    final observer = await _pumpApp(tester);
    expect(find.byType(OrganizerDashboardScreen), findsOneWidget);

    // Dashboard → Scan QR
    await tester.tap(find.text('Scan QR'));
    await _settle(tester);
    expect(find.byType(OrganizerScanScreen), findsOneWidget);
    expect(observer.pushed, contains(AppRoutes.organizerScan));

    // Scan QR → Profil
    await tester.tap(find.text('Profil'));
    await _settle(tester);
    expect(find.byType(OrganizerProfileScreen), findsOneWidget);
    expect(observer.pushed, contains(AppRoutes.organizerProfile));

    // Profil → Dashboard
    await tester.tap(find.text('Dashboard'));
    await _settle(tester);
    expect(find.byType(OrganizerDashboardScreen), findsOneWidget);
    expect(observer.pushed, contains(AppRoutes.organizerDashboard));

    // Tidak ada layar kosong/berkedip: tidak ada exception selama transisi.
    expect(tester.takeException(), isNull);
  });

  testWidgets('tab Scan QR hanya menampilkan daftar event (tanpa kamera)', (
    tester,
  ) async {
    await _pumpApp(tester);

    await tester.tap(find.text('Scan QR'));
    await _settle(tester);

    // Kamera baru dimulai setelah pengguna memilih event; tab ini hanya daftar.
    expect(find.byType(OrganizerScanScreen), findsOneWidget);
    expect(
      find.byType(CameraScannerView),
      findsNothing,
      reason: 'Tab Scan QR tidak boleh membuka kamera secara otomatis.',
    );
  });

  testWidgets('bidang hitam bottom navigation diam saat berpindah tab', (
    tester,
  ) async {
    await _pumpApp(tester);

    final initial = tester.getRect(find.byType(NavigationBar).first);

    // Semua NavigationBar yang sedang terpasang (termasuk sisa route lama saat
    // transisi) harus berada pada posisi dan ukuran yang sama persis.
    void expectStable() {
      final finder = find.byType(NavigationBar);
      expect(finder, findsWidgets);
      for (var i = 0; i < finder.evaluate().length; i++) {
        expect(tester.getRect(finder.at(i)), initial);
      }
    }

    for (final label in <String>['Scan QR', 'Profil', 'Dashboard', 'Scan QR']) {
      await tester.tap(find.text(label).last);
      // Periksa di tengah animasi konten dan setelah animasi selesai.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expectStable();
      await _settle(tester);
      expectStable();
    }

    expect(tester.takeException(), isNull);
  });

  // Kasus yang dilaporkan: Scan QR → Dashboard dan Profil → Dashboard.
  // Diuji terpisah dengan sampling frame rapat karena sebelumnya hanya arah
  // MENUJU Dashboard yang memakai `MaterialPageRoute` 280 ms sehingga seluruh
  // halaman (termasuk bottom navigation) ikut bergeser dan memudar.
  for (final from in <String>['Scan QR', 'Profil']) {
    testWidgets('$from → Dashboard: background bottom navigation diam', (
      tester,
    ) async {
      await _pumpApp(tester);

      final initial = tester.getRect(find.byType(NavigationBar).first);

      // Menuju tab asal lebih dulu.
      await tester.tap(find.text(from).last);
      await _settle(tester);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Kembali ke Dashboard sambil memeriksa setiap frame.
      await tester.tap(find.text('Dashboard').last);
      await tester.pump();
      for (var frame = 0; frame < 12; frame++) {
        final finder = find.byType(NavigationBar);
        for (var i = 0; i < finder.evaluate().length; i++) {
          expect(
            tester.getRect(finder.at(i)),
            initial,
            reason:
                'Frame $frame: background bottom navigation bergeser atau '
                'berubah ukuran saat berpindah dari $from ke Dashboard.',
          );
        }
        await tester.pump(const Duration(milliseconds: 40));
      }
      await _settle(tester);

      // Hanya indikator/ikon aktif yang berubah: Dashboard kini terpilih.
      final nav = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(nav.selectedIndex, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('notifikasi tetap dapat dibuka dari AppBar', (tester) async {
    await _pumpApp(tester);

    expect(find.byTooltip('Notifikasi'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifikasi'));
    await _settle(tester);

    // Halaman notifikasi terbuka; kembali ke dashboard berfungsi.
    expect(find.textContaining('Notifikasi'), findsWidgets);
    await tester.pageBack();
    await _settle(tester);
    expect(find.byType(OrganizerDashboardScreen), findsOneWidget);
  });

  testWidgets('posisi & tampilan header sama di Dashboard, Scan QR, dan Profil', (
    tester,
  ) async {
    await _pumpApp(tester);

    /// Posisi vertikal ikon notifikasi (referensi: halaman Scan QR/Profil).
    double bellTop() => tester.getRect(find.byTooltip('Notifikasi')).top;

    /// Header tab utama memakai wordmark yang sama.
    void expectBrandHeader() {
      expect(
        find.byKey(const Key('organizer-brand-wordmark')),
        findsOneWidget,
      );
    }

    expectBrandHeader();
    final dashboardTop = bellTop();

    await tester.tap(find.text('Scan QR'));
    await _settle(tester);
    expectBrandHeader();
    final scanTop = bellTop();

    await tester.tap(find.text('Profil'));
    await _settle(tester);
    expectBrandHeader();
    final profileTop = bellTop();

    // Tinggi toolbar dipakai bersama (60 dp) sehingga posisi ikon notifikasi
    // tidak lagi berbeda antar halaman.
    expect(scanTop, dashboardTop);
    expect(profileTop, dashboardTop);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Scan QR dan Profil memakai dekorasi latar yang sama', (
    tester,
  ) async {
    await _pumpApp(tester);

    expect(find.byType(OrganizerPageBackground), findsOneWidget);

    await tester.tap(find.text('Scan QR'));
    await _settle(tester);
    expect(find.byType(OrganizerPageBackground), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await _settle(tester);
    expect(find.byType(OrganizerPageBackground), findsOneWidget);

    // Kanvas hangat dipakai sebagai latar, bukan abu-abu netral.
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
    expect(scaffold.backgroundColor, Colors.transparent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tiga tab utama tidak overflow di berbagai ukuran HP', (
    tester,
  ) async {
    const sizes = <Size>[
      Size(320, 568), // ponsel kecil
      Size(360, 640), // ponsel umum
      Size(390, 844), // ponsel tinggi
      Size(412, 915), // ponsel besar
      Size(768, 1024), // tablet portrait
      Size(844, 390), // ponsel landscape
    ];

    for (final size in sizes) {
      await _pumpApp(tester, size: size);
      expect(tester.takeException(), isNull, reason: 'Dashboard $size');

      await tester.tap(find.text('Scan QR').last);
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: 'Scan QR $size');

      await tester.tap(find.text('Profil').last);
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: 'Profil $size');

      // Bottom navigation tetap terlihat penuh di bagian bawah layar.
      final navRect = tester.getRect(find.byType(NavigationBar).first);
      expect(navRect.bottom, lessThanOrEqualTo(size.height));
      expect(navRect.top, greaterThan(size.height * 0.7));
    }
  });
}
