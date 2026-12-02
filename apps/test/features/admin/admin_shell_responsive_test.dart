/// Pengujian tata letak responsif kerangka halaman Admin.
///
/// Memastikan kerangka Admin (AppBar bersama, sidebar desktop, bottom
/// navigation mobile) tampil pada breakpoint yang benar dan tidak menimbulkan
/// overflow pada layar sempit, tanpa bergantung pada backend.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/core/errors/app_exception.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_dashboard_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_profile_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/tabs/admin_tab_controller.dart';
import 'package:e_ticket_event_qr_scane/features/admin/shell/admin_app_bar.dart';
import 'package:e_ticket_event_qr_scane/features/admin/shell/admin_shell.dart';
import 'package:e_ticket_event_qr_scane/features/admin/shell/admin_widgets.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/providers/notification_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/notification/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';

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

class _EmptyNotificationService extends NotificationService {
  int listCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> listNotifications({
    Map<String, dynamic>? query,
  }) async {
    listCalls++;
    return const <Map<String, dynamic>>[];
  }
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
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(_FakeAuthService('Sari'))..restoreSession(),
      ),
      // Halaman Profil memuat kontrol tema sehingga state tema perlu tersedia.
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ],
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
  test('pesan ringkasan Admin membedakan koneksi dan sesi', () {
    expect(
      adminOverviewErrorMessage(
        const NetworkException('Tidak dapat terhubung ke server'),
      ),
      contains('Backend belum dapat dijangkau'),
    );
    expect(
      adminOverviewErrorMessage(
        const AuthException('Sesi tidak berlaku', statusCode: 401),
      ),
      contains('Masuk ulang'),
    );
  });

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

  testWidgets('lonceng Admin membuka daftar dari NotificationProvider', (
    tester,
  ) async {
    final service = _EmptyNotificationService();
    final provider = NotificationProvider(notificationService: service);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<NotificationProvider>.value(value: provider),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AdminShell(
            child: SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Notifikasi'), findsOneWidget);
    expect(service.listCalls, 1);
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada pemberitahuan baru.'), findsOneWidget);
    expect(service.listCalls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profil Admin tidak overflow pada ponsel dan desktop', (
    tester,
  ) async {
    for (final size in const <Size>[Size(320, 568), Size(1280, 900)]) {
      await _setSurface(tester, size);
      await tester.pumpWidget(_wrap(const AdminProfileScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('admin-profile-avatar')), findsOneWidget);
      expect(find.text('Informasi Akun'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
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
      final wordmarkText = find.descendant(
        of: find.byKey(const Key('admin-brand-wordmark')),
        matching: find.byType(RichText),
      );
      final wordmarkRect = tester.getRect(wordmarkText);
      final notificationRect = tester.getRect(find.byTooltip('Notifikasi'));
      final topPadding = size.width >= 600 ? 8.0 : 0.0;
      expect(
        wordmarkRect.top,
        closeTo(
          (AdminAppBar.toolbarHeight - wordmarkRect.height) / 2 +
              (14 + topPadding) / 2,
          1,
        ),
      );
      expect(
        notificationRect.center.dy,
        closeTo(wordmarkRect.center.dy, 1),
      );

      final eventGrid = find.byType(AdminStatGrid).first;
      final tileBoxes = find
          .descendant(
            of: eventGrid,
            matching: find.byWidgetPredicate(
              (widget) => widget is SizedBox && widget.height == 144,
            ),
          )
          .evaluate()
          .map((element) => element.widget as SizedBox)
          .toList();
      expect(tileBoxes, hasLength(5));
      final tileSizes = tileBoxes
          .map((tile) => tester.getSize(find.byWidget(tile)))
          .toList();
      for (final tileSize in tileSizes.skip(1)) {
        expect(tileSize.width, tileSizes.first.width);
        expect(tileSize.height, tileSizes.first.height);
      }

      for (var gridIndex = 0; gridIndex < 2; gridIndex++) {
        final grid = find.byType(AdminStatGrid).at(gridIndex);
        final statTiles = find.descendant(
          of: grid,
          matching: find.byType(AdminStatTile),
        );
        final tileCount = statTiles.evaluate().length;
        for (var tileIndex = 0; tileIndex < tileCount; tileIndex++) {
          final tile = statTiles.at(tileIndex);
          final containers = find.descendant(
            of: tile,
            matching: find.byType(Container),
          );
          final iconContainer = containers.at(1);
          final icon = find.descendant(
            of: tile,
            matching: find.byType(Icon),
          );
          final textWidgets = find.descendant(
            of: tile,
            matching: find.byType(Text),
          );
          final value = textWidgets.first;
          final label = textWidgets.last;
          expect(
            tester.getCenter(value).dx,
            closeTo(tester.getCenter(icon).dx, 1),
          );
          expect(
            tester.getRect(iconContainer).left,
            closeTo(tester.getRect(label).left, 1),
          );
        }
      }
      expect(tester.takeException(), isNull);
    }
  });
}
