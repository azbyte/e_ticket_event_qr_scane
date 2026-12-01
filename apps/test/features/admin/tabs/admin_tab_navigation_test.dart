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

void main() {
  testWidgets(
    'navbar admin mengganti Bisnis dengan Profil dan menghapus tombol profil kiri atas dashboard',
    (tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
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

      // Navbar bawah: Bisnis hilang, digantikan oleh Profil.
      expect(find.text('Bisnis'), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Moderasi'), findsOneWidget);
      expect(find.text('Akun'), findsOneWidget);
      expect(find.text('Support'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);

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

      // Ketuk tab Akun -> menampilkan Pengelolaan Akun Platform tanpa TabBar role di atas.
      await tester.tap(find.text('Akun'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Pengelolaan Akun Platform'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Semua Akun'), findsNothing);
      expect(find.text('Participant'), findsNothing);

      await tester.tap(find.text('Peran: Semua'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Peserta').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('Organizer Event Nusantara'), findsNothing);

      // Ketuk tab Profil pada navbar bawah -> menampilkan AdminProfileScreen.
      await tester.tap(find.text('Profil'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(AdminProfileScreen), findsOneWidget);
      expect(find.text('Profil Administrator'), findsOneWidget);
    },
  );
}
