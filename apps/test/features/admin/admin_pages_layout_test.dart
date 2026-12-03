import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/account_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_settings_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/audit_log_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/event_moderation_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/package_form_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/package_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/report_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/subscription_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/transaction_revenue_screen.dart';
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
    'id': 'usr-admin-01',
    'name': 'Sari',
    'email': 'sari@example.com',
    'username': 'sari',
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

/// Halaman turunan yang tidak memerlukan backend pada pengujian tata letak.
final Map<String, Widget> _pages = <String, Widget>{
  'akun': const AccountManagementScreen(),
  'moderasi': EventModerationScreen(repository: _StubEventRepository()),
  'bantuan': ReportManagementScreen(reportProvider: _StubReportProvider()),
  'paket': const PackageManagementScreen(),
  'form paket': const PackageFormScreen(),
  'langganan': const SubscriptionManagementScreen(),
  'transaksi': const TransactionRevenueScreen(),
  'audit': const AuditLogScreen(),
  'pengaturan': const AdminSettingsScreen(),
};

void main() {
  for (final entry in _pages.entries) {
    testWidgets('halaman ${entry.key} tidak overflow di ponsel dan desktop', (
      tester,
    ) async {
      for (final size in const <Size>[Size(320, 640), Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: entry.value,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));

        expect(tester.takeException(), isNull);
      }
    });
  }
}
