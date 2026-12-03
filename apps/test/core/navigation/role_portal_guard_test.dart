import 'package:e_ticket_event_qr_scane/app_router.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';
import 'package:e_ticket_event_qr_scane/core/widgets/app_drawer.dart';
import 'package:e_ticket_event_qr_scane/features/admin/tabs/admin_tab_controller.dart';
import 'package:e_ticket_event_qr_scane/features/home/screens/home_screen.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/shell/access_denied_screen.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/tabs/organizer_tab_controller.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _RoleFakeAuthService extends AuthService {
  _RoleFakeAuthService(this.userPayload);

  final Map<String, dynamic>? userPayload;

  @override
  Future<Map<String, dynamic>> me() async {
    if (userPayload == null) {
      throw Exception('Belum login');
    }
    return userPayload!;
  }

  @override
  Future<void> logout() async {}
}

Widget _wrapWithRole({
  required Map<String, dynamic>? userPayload,
  required Widget home,
  Key? providerKey,
  NavigatorObserver? observer,
}) {
  return MultiProvider(
    key: providerKey,
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        lazy: false,
        create: (_) =>
            AuthProvider(_RoleFakeAuthService(userPayload))..restoreSession(),
      ),
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      onGenerateRoute: AppRouter.generateRoute,
      navigatorObservers: [?observer],
      home: home,
    ),
  );
}

void main() {
  testWidgets(
    'AppDrawer menyembunyikan portal Organizer, Staf, dan Admin bagi attendee dan tamu',
    (tester) async {
      tester.view.physicalSize = const Size(420, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapWithRole(
          userPayload: <String, dynamic>{
            'id': 'att-1',
            'name': 'Peserta Uji',
            'email': 'peserta@example.com',
            'role': 'attendee',
          },
          home: const Scaffold(body: AppDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jelajahi Event'), findsOneWidget);
      expect(find.text('Tiket Saya'), findsOneWidget);
      expect(find.text('Portal Penyelenggara'), findsNothing);
      expect(find.text('Portal Staf & Scanner'), findsNothing);
      expect(find.text('Portal Admin'), findsNothing);
      await tester.scrollUntilVisible(find.text('Keluar'), 200);
      expect(find.text('Keluar'), findsOneWidget);
      expect(find.text('Masuk (Login)'), findsNothing);
    },
  );

  testWidgets(
    'AppDrawer hanya menampilkan portal sesuai peran organizer atau admin',
    (tester) async {
      tester.view.physicalSize = const Size(420, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrapWithRole(
          providerKey: const ValueKey<String>('org-drawer'),
          userPayload: <String, dynamic>{
            'id': 'org-1',
            'name': 'EO Uji',
            'email': 'eo@example.com',
            'role': 'organizer',
          },
          home: const Scaffold(body: AppDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Portal Penyelenggara'), findsOneWidget);
      expect(find.text('Portal Staf & Scanner'), findsOneWidget);
      expect(find.text('Portal Admin'), findsNothing);

      await tester.pumpWidget(
        _wrapWithRole(
          providerKey: const ValueKey<String>('adm-drawer'),
          userPayload: <String, dynamic>{
            'id': 'adm-1',
            'name': 'Admin Uji',
            'email': 'admin@example.com',
            'role': 'admin',
          },
          home: const Scaffold(body: AppDrawer()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Portal Admin'), findsOneWidget);
      expect(find.text('Portal Penyelenggara'), findsNothing);
      expect(find.text('Portal Staf & Scanner'), findsNothing);
    },
  );

  testWidgets(
    'HomeScreen menyembunyikan kartu portal Admin dan Organizer bagi pengguna non-berwenang',
    (tester) async {
      await tester.pumpWidget(
        _wrapWithRole(
          userPayload: <String, dynamic>{
            'id': 'att-1',
            'name': 'Peserta',
            'email': 'peserta@example.com',
            'role': 'attendee',
          },
          home: const HomeScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Peserta'), findsOneWidget);
      expect(find.text('Penyelenggara'), findsNothing);
      expect(find.text('Staf Check-in'), findsNothing);
      expect(find.text('Admin Platform'), findsNothing);
    },
  );

  testWidgets(
    'AdminTabController dan OrganizerTabController menampilkan AccessDeniedScreen jika dibuka attendee',
    (tester) async {
      final attendee = <String, dynamic>{
        'id': 'att-1',
        'name': 'Peserta',
        'email': 'peserta@example.com',
        'role': 'attendee',
      };

      await tester.pumpWidget(
        _wrapWithRole(
          providerKey: const ValueKey<String>('adm-controller-att'),
          userPayload: attendee,
          home: const AdminTabController(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AccessDeniedScreen), findsOneWidget);
      expect(
        find.text('Halaman ini khusus untuk Administrator Platform.'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        _wrapWithRole(
          providerKey: const ValueKey<String>('org-controller-att'),
          userPayload: attendee,
          home: const OrganizerTabController(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AccessDeniedScreen), findsOneWidget);
      expect(
        find.text('Halaman ini khusus untuk Penyelenggara Acara (Organizer).'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppRouter membatasi rute staff bagi attendee ke AccessDeniedScreen',
    (tester) async {
      await tester.pumpWidget(
        _wrapWithRole(
          userPayload: <String, dynamic>{
            'id': 'att-1',
            'name': 'Peserta',
            'email': 'peserta@example.com',
            'role': 'attendee',
          },
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.staffDashboard),
                child: const Text('Buka Staff'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buka Staff'));
      await tester.pumpAndSettle();

      expect(find.byType(AccessDeniedScreen), findsOneWidget);
    },
  );
}
