import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';
import 'package:e_ticket_event_qr_scane/features/home/screens/home_screen.dart';
import 'package:e_ticket_event_qr_scane/features/staff/screens/staff_dashboard_screen.dart';
import 'package:e_ticket_event_qr_scane/models/user/user_model.dart';
import 'package:e_ticket_event_qr_scane/models/user/user_role.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

AuthProvider _createAuthProvider({UserRole? role, String? name}) {
  final provider = AuthProvider(AuthService());
  if (role != null) {
    provider.setUser(
      UserModel(
        id: 'usr-${role.name}',
        name: name ?? 'Pengguna ${role.name}',
        email: '${role.name}@example.com',
        role: role,
      ),
    );
  }
  return provider;
}

Widget _wrapWithRouter({
  required AuthProvider authProvider,
  required Widget home,
  required List<String?> pushedRoutes,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ],
    child: MaterialApp(
      key: UniqueKey(),
      home: home,
      onGenerateRoute: (settings) {
        pushedRoutes.add(settings.name);
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const Scaffold(body: SizedBox.shrink()),
        );
      },
    ),
  );
}

void main() {
  testWidgets(
    'tombol AppBar HomeScreen memakai named route Login saat tamu',
    (tester) async {
      final guestRoutes = <String?>[];
      await tester.pumpWidget(
        _wrapWithRouter(
          authProvider: _createAuthProvider(),
          home: const HomeScreen(),
          pushedRoutes: guestRoutes,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byTooltip('Masuk'), findsOneWidget);
      await tester.tap(find.byTooltip('Masuk'));
      await tester.pumpAndSettle();
      expect(guestRoutes, contains(AppRoutes.login));
    },
  );

  testWidgets(
    'tombol AppBar HomeScreen memakai named route Portal Akun sesuai peran saat login',
    (tester) async {
      final organizerRoutes = <String?>[];
      await tester.pumpWidget(
        _wrapWithRouter(
          authProvider: _createAuthProvider(role: UserRole.organizer),
          home: const HomeScreen(),
          pushedRoutes: organizerRoutes,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byTooltip('Portal Akun'), findsOneWidget);
      await tester.tap(find.byTooltip('Portal Akun'));
      await tester.pumpAndSettle();
      expect(organizerRoutes, contains(AppRoutes.organizerDashboard));
    },
  );

  testWidgets(
    'StaffDashboardScreen menolak peserta, admin, dan pengguna belum login dengan AccessDeniedScreen',
    (tester) async {
      for (final role in <UserRole?>[
        null,
        UserRole.attendee,
        UserRole.admin,
      ]) {
        await tester.pumpWidget(
          _wrapWithRouter(
            authProvider: _createAuthProvider(role: role),
            home: const StaffDashboardScreen(),
            pushedRoutes: <String?>[],
          ),
        );
        await tester.pump();

        expect(
          find.text('Akses Dibatasi'),
          findsOneWidget,
          reason: 'Peran $role semestinya ditolak di StaffDashboardScreen',
        );
        expect(find.text('Dashboard Staf Event'), findsNothing);
      }
    },
  );

  testWidgets(
    'StaffDashboardScreen mengizinkan akun staf ketika login',
    (tester) async {
      await tester.pumpWidget(
        _wrapWithRouter(
          authProvider: _createAuthProvider(
            role: UserRole.staff,
            name: 'Staf Gate',
          ),
          home: const StaffDashboardScreen(),
          pushedRoutes: <String?>[],
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Akses Dibatasi'), findsNothing);
      expect(find.text('Dashboard Staf Event'), findsOneWidget);
    },
  );
}
