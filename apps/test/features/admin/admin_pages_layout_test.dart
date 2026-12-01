import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/account_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_settings_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/audit_log_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/package_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/subscription_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/transaction_revenue_screen.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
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

/// Halaman turunan yang tidak memerlukan backend pada pengujian tata letak.
final Map<String, Widget> _pages = <String, Widget>{
  'akun': const AccountManagementScreen(),
  'paket': const PackageManagementScreen(),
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
