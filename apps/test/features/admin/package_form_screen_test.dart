import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/package_form_screen.dart';
import 'package:e_ticket_event_qr_scane/models/admin/admin_package_model.dart';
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

Widget _wrap(Widget child) {
  return ChangeNotifierProvider<AuthProvider>(
    create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

AdminPackageModel _durationPlan() => AdminPackageModel(
  id: 'pkg-durasi',
  name: 'Premium',
  description: 'Paket berbasis waktu.',
  price: 150000,
  billingMode: AdminPackageModel.billingModeDuration,
  durationValue: 3,
  durationUnit: 'month',
  status: 'active',
  isFree: false,
  maxActiveEvents: 5,
  maxTicketsPerEvent: 500,
  maxStaffPerEvent: 5,
  hasAdvancedReports: true,
  hasExportAttendees: true,
  hasCustomBranding: false,
  hasAnalytics: false,
  createdAt: DateTime(2026, 1, 1),
);

AdminPackageModel _quotaPlan() => AdminPackageModel(
  id: 'pkg-kuota',
  name: 'Event Pro',
  description: 'Paket berbasis kuota event.',
  price: 100000,
  billingMode: AdminPackageModel.billingModeEventQuota,
  eventsQuota: 10,
  status: 'active',
  isFree: false,
  maxActiveEvents: null,
  maxTicketsPerEvent: 500,
  maxStaffPerEvent: 5,
  hasAdvancedReports: true,
  hasExportAttendees: true,
  hasCustomBranding: false,
  hasAnalytics: false,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  testWidgets('form paket menampilkan konfigurasi sesuai jenis paket yang dipilih', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(const PackageFormScreen()));
    await tester.pumpAndSettle();

    // Default: paket berbasis durasi â†’ hanya konfigurasi durasi yang tampil.
    expect(find.byKey(const Key('package-form-duration-value')), findsOneWidget);
    expect(find.byKey(const Key('package-form-duration-unit')), findsOneWidget);
    expect(find.byKey(const Key('package-form-events-quota')), findsNothing);

    // Berpindah ke paket kuota â†’ konfigurasi durasi disembunyikan.
    final quotaOption = find.byKey(
      const Key('package-form-billing-mode-event_quota'),
    );
    await tester.ensureVisible(quotaOption);
    await tester.tap(quotaOption);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('package-form-events-quota')), findsOneWidget);
    expect(find.byKey(const Key('package-form-duration-value')), findsNothing);
    expect(find.byKey(const Key('package-form-duration-unit')), findsNothing);
    expect(tester.takeException(), isNull);

    // Kembali ke durasi â†’ konfigurasi kuota disembunyikan lagi.
    final durationOption = find.byKey(
      const Key('package-form-billing-mode-duration'),
    );
    await tester.ensureVisible(durationOption);
    await tester.tap(durationOption);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('package-form-duration-value')), findsOneWidget);
    expect(find.byKey(const Key('package-form-events-quota')), findsNothing);
  });

  testWidgets('form edit membaca konfigurasi paket kuota dan paket durasi yang tersimpan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(PackageFormScreen(key: const ValueKey('edit-kuota'), initial: _quotaPlan())));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('package-form-events-quota')), findsOneWidget);
    expect(find.byKey(const Key('package-form-duration-value')), findsNothing);
    final quotaField = tester.widget<TextFormField>(
      find.byKey(const Key('package-form-events-quota')),
    );
    expect(quotaField.controller?.text, '10');
    expect(find.text('Event Pro'), findsOneWidget);

    await tester.pumpWidget(_wrap(PackageFormScreen(key: const ValueKey('edit-durasi'), initial: _durationPlan())));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('package-form-duration-value')), findsOneWidget);
    expect(find.byKey(const Key('package-form-events-quota')), findsNothing);
    final durationField = tester.widget<TextFormField>(
      find.byKey(const Key('package-form-duration-value')),
    );
    expect(durationField.controller?.text, '3');
    expect(find.text('Premium'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
