/// Pengujian tata letak responsif kerangka halaman Admin.
///
/// Memastikan kerangka Admin (AppBar bersama, sidebar desktop, bottom
/// navigation mobile) tampil pada breakpoint yang benar dan tidak menimbulkan
/// overflow pada layar sempit, tanpa bergantung pada backend.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_dashboard_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_profile_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/tabs/admin_tab_controller.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService(this.userName);

  final String userName;

  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'usr-admin-01',
    'name': userName,
    'email': 'sari@example.com',
    'username': 'sari',
    'role': 'admin',
  };

  @override
  Future<void> logout() async {}
}

/// Halaman uji sederhana yang mengisi area isi tab.
class _DummyTab extends StatelessWidget {
  const _DummyTab(this.label);

  final String label;

  @override
  Widget build(BuildContext context) =>
      Center(child: Text(label, textDirection: TextDirection.ltr));
}

Widget _wrap(Widget child) {
  return ChangeNotifierProvider<AuthProvider>(
    create: (_) => AuthProvider(_FakeAuthService('Sari'))..restoreSession(),
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

Future<void> _setSurface(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('tab Admin memakai bottom navigation pada layar ponsel', (
    tester,
  ) async {
    await _setSurface(tester, const Size(390, 844));
    await tester.pumpWidget(
      _wrap(
        const AdminTabController(
          customScreens: <Widget>[_DummyTab('satu'), _DummyTab('dua')],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Portal Admin'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tab Admin memakai sidebar pada layar desktop', (tester) async {
    await _setSurface(tester, const Size(1280, 900));
    await tester.pumpWidget(
      _wrap(
        const AdminTabController(
          customScreens: <Widget>[_DummyTab('satu'), _DummyTab('dua')],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Portal Admin'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profil Admin tampil tanpa overflow pada layar sempit', (
    tester,
  ) async {
    await _setSurface(tester, const Size(320, 568));
    await tester.pumpWidget(_wrap(const AdminProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('admin-profile-avatar')), findsOneWidget);
    expect(find.text('Informasi Akun'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard Admin menampilkan banner sapaan di desktop dan '
      'ponsel', (tester) async {
    for (final size in const <Size>[Size(360, 720), Size(1280, 900)]) {
      await _setSurface(tester, size);
      await tester.pumpWidget(
        _wrap(
          AdminDashboardScreen(
            embedded: false,
            eventsLoader: () async => const <Map<String, dynamic>>[],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('admin-dashboard-greeting')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
