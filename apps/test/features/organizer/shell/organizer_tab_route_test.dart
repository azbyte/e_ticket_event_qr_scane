/// Regresi: background hitam bottom navigation tidak boleh bergerak saat
/// berpindah tab Organizer.
///
/// Akar masalah yang dijaga di sini: `WidgetsApp` memeriksa `MaterialApp.routes`
/// **sebelum** `onGenerateRoute`. Selama `/organizer` (Dashboard) terdaftar di
/// peta itu, Dashboard memakai `MaterialPageRoute` bawaan sehingga transisi tema
/// (`AppPageTransitionsBuilder`: slide 6 % + fade 280 ms) berlaku untuk
/// **seluruh halaman**, termasuk `bottomNavigationBar` — itulah yang terlihat
/// sebagai background hitam bergeser/bergetar ketika berpindah dari Scan QR
/// atau Profil ke Dashboard. Tab lain (`/organizer/scan`, `/organizer/profile`)
/// tidak terdaftar sehingga tetap stabil; itulah sebabnya gejalanya asimetris.
library;

import 'package:e_ticket_event_qr_scane/app.dart';
import 'package:e_ticket_event_qr_scane/app_router.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Auth palsu: sesi Organizer aktif tanpa jaringan.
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

/// Mencatat route yang dipasang agar tipe & durasinya dapat diperiksa.
class _RouteLog extends NavigatorObserver {
  final List<Route<dynamic>> routes = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.add(route);
    super.didPush(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) routes.add(newRoute);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

void main() {
  group('Peta route statis', () {
    test('tidak mendaftarkan route tab Organizer', () {
      final routes = MyApp.buildStaticRoutes();
      for (final path in <String>[
        AppRoutes.organizerDashboard,
        AppRoutes.organizerScan,
        AppRoutes.organizerProfile,
      ]) {
        // Bila salah satu terdaftar di sini, `onGenerateRoute` tidak dipakai
        // dan `appTabRoute` (tanpa transisi level halaman) dilewati.
        expect(
          routes.containsKey(path),
          isFalse,
          reason:
              '$path tidak boleh ada di MaterialApp.routes: entri di sana '
              'memaksa MaterialPageRoute 280 ms untuk seluruh halaman '
              '(termasuk bottom navigation).',
        );
      }
    });
  });

  group('Resolusi route tab melalui MaterialApp', () {
    // Satu test per tab: route diperiksa tepat setelah `pushNamed` (observer
    // dipanggil sinkron oleh Navigator), sebelum halaman dibangun, sehingga
    // tidak ada pemuatan data jaringan di dalam pengujian routing ini.
    for (final path in <String>[
      AppRoutes.organizerScan,
      AppRoutes.organizerDashboard,
      AppRoutes.organizerProfile,
    ]) {
      testWidgets('$path memakai route tanpa transisi halaman', (tester) async {
        final log = _RouteLog();
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              navigatorObservers: <NavigatorObserver>[log],
              routes: MyApp.buildStaticRoutes(),
              onGenerateRoute: AppRouter.generateRoute,
              onGenerateInitialRoutes: (_) => <Route<dynamic>>[
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('start')),
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed(path);

        final route = log.routes.last;
        expect(
          route,
          isA<PageRouteBuilder<void>>(),
          reason:
              '$path harus memakai appTabRoute dari AppRouter. Bila tipe ini '
              'MaterialPageRoute, berarti route terdaftar di '
              'MaterialApp.routes sehingga transisi 280 ms menggeser seluruh '
              'halaman (termasuk bottom navigation).',
        );
        final pageRoute = route as PageRoute<void>;
        expect(
          pageRoute.transitionDuration,
          Duration.zero,
          reason: '$path tidak boleh punya transisi level halaman.',
        );
        expect(
          pageRoute.reverseTransitionDuration,
          Duration.zero,
          reason: path,
        );
      });
    }
  });
}
