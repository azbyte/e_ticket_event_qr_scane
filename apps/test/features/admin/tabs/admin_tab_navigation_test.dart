import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_profile_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/tabs/admin_tab_controller.dart';
import 'package:e_ticket_event_qr_scane/models/event/event_model.dart';
import 'package:e_ticket_event_qr_scane/models/report/support_report_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/providers/report_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_contract.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'admin-1',
    'name': 'Super Admin',
    'email': 'admin@example.com',
    'username': 'admin',
    'role': 'admin',
  };

  @override
  Future<void> logout() async {}
}

class _StubEventRepository implements OrganizerEventRepository {
  @override
  Future<List<EventModel>> listPlatformEvents({
    OrganizerEventFilter filter = OrganizerEventFilter.all,
    String search = '',
  }) async => const <EventModel>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubReportProvider extends ReportProvider {
  @override
  Future<bool> loadReports({Map<String, dynamic>? query}) async => true;

  @override
  List<SupportReportModel> get reports => const <SupportReportModel>[];
}

void _expectAccountTitleSearchSpacing(WidgetTester tester) {
  final titleRect = tester.getRect(find.text('Pengelolaan Akun Platform'));
  final searchRect = tester.getRect(find.byType(TextField).first);
  expect(searchRect.top - titleRect.bottom, closeTo(titleRect.top, 1));
}

void main() {
  testWidgets(
    'navbar admin mengganti Bisnis dengan Profil dan menghapus tombol profil kiri atas dashboard',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(
              create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
            ),
            // Tab Profil memuat kontrol tema sehingga state tema perlu ada.
            ChangeNotifierProvider<ThemeProvider>(
              create: (_) => ThemeProvider(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: AdminTabController(
              eventRepository: _StubEventRepository(),
              reportProvider: _StubReportProvider(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Navbar bawah: Bisnis hilang, digantikan oleh Profil. Label tidak lagi
      // tampil (navigasi hanya ikon), jadi susunan menu diperiksa dari
      // `destinations` NavigationBar.
      final navbar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      final labels = navbar.destinations
          .cast<NavigationDestination>()
          .map((destination) => destination.label)
          .toList();
      expect(labels, <String>[
        'Dashboard',
        'Moderasi',
        'Akun',
        'Bantuan',
        'Profil',
      ]);
      expect(
        navbar.labelBehavior,
        NavigationDestinationLabelBehavior.alwaysHide,
      );
      expect(find.byKey(const Key('admin-brand-wordmark')), findsOneWidget);
      expect(find.byTooltip('Notifikasi'), findsOneWidget);

      // Tombol Profil di kiri atas AppBar dashboard tidak ada lagi.
      expect(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.byType(CircleAvatar),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.byTooltip('Profil'),
        ),
        findsNothing,
      );

      // Bagian Navigasi Modul Operasional tidak lagi ditampilkan di dashboard.
      expect(find.text('Navigasi Modul Operasional'), findsNothing);
      expect(find.text('Pengelolaan akun'), findsNothing);
      expect(find.text('Moderasi & Semua Event Platform'), findsNothing);

      await tester.tap(find.byIcon(Icons.approval_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.text('Moderasi & Event Platform'),
        ),
        findsOneWidget,
      );

      // Tab Akun menampilkan daftar tanpa filter peran terpisah.
      await tester.tap(find.byIcon(Icons.manage_accounts_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('admin-brand-wordmark')), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.text('Pengelolaan Akun Platform'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(find.text('Pengelolaan Akun Platform'))
            .style
            ?.fontSize,
        22,
      );
      _expectAccountTitleSearchSpacing(tester);

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pump();
      _expectAccountTitleSearchSpacing(tester);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      expect(find.text('Pengelolaan Akun Platform'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Semua Akun'), findsNothing);
      expect(find.text('Participant'), findsNothing);
      expect(find.text('Peran: Semua'), findsNothing);

      final accountList = find.byType(Scrollable).last;
      await tester.scrollUntilVisible(
        find.text('Organizer Event Nusantara'),
        250,
        scrollable: accountList,
      );
      expect(find.text('Organizer Event Nusantara'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Budi Santoso'),
        250,
        scrollable: accountList,
      );
      expect(find.text('Budi Santoso'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.support_agent_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('admin-brand-wordmark')), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.text('Pusat Bantuan Admin'),
        ),
        findsOneWidget,
      );

      // Ketuk tab Profil pada navbar bawah -> menampilkan AdminProfileScreen.
      await tester.tap(find.byIcon(Icons.person_outline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AdminProfileScreen), findsOneWidget);
      expect(find.text('Profil Administrator'), findsOneWidget);
    },
  );
}
