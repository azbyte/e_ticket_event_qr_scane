import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/admin_settings_screen.dart';
import 'package:e_ticket_event_qr_scane/models/admin/admin_settings_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_settings_service.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'usr-admin-01',
    'name': 'Sari Admin',
    'email': 'sari@example.com',
    'username': 'sari',
    'role': 'admin',
  };

  @override
  Future<void> logout() async {}
}

class _FakeAdminSettingsService extends AdminSettingsService {
  _FakeAdminSettingsService({this.failOnce = false}) : super.forTesting();

  bool failOnce;
  PlatformSettingsModel current = PlatformSettingsModel(
    platformName: 'E-Ticket Event Platform',
    contactEmail: 'support@eventplatform.id',
    contactPhone: '+62 812-3456-7890',
    orderPaymentTimeoutMinutes: 120,
    termsOfServiceUrl: 'https://eventplatform.id/terms',
    privacyPolicyUrl: 'https://eventplatform.id/privacy',
    refundPolicySummary: 'Refund mengikuti kebijakan tiap event.',
    lastUpdatedAt: DateTime(2026, 12, 1),
    lastUpdatedBy: 'Super Admin',
  );

  final List<PlatformSettingsModel> savedUpdates = <PlatformSettingsModel>[];

  @override
  Future<PlatformSettingsModel> getSettings() async {
    if (failOnce) {
      failOnce = false;
      throw const FormatException('Koneksi terputus sementara');
    }
    return current;
  }

  @override
  Future<bool> updateSettings(
    PlatformSettingsModel newSettings, {
    required String actorId,
    required String actorName,
    String? reason,
  }) async {
    savedUpdates.add(newSettings);
    current = newSettings;
    return true;
  }
}

Widget _wrapWithAuth(Widget child) {
  return ChangeNotifierProvider<AuthProvider>(
    create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  testWidgets(
    'pengaturan admin menghapus komisi tiket serta biaya layanan tetap dan menampilkan info biaya sistem 10%',
    (tester) async {
      for (final size in const <Size>[Size(320, 640), Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final service = _FakeAdminSettingsService();
        await tester.pumpWidget(
          _wrapWithAuth(AdminSettingsScreen(service: service)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Konfigurasi Order & Biaya Sistem'), findsOneWidget);
        expect(find.textContaining('10%'), findsOneWidget);
        expect(
          find.text('Batas Waktu Pembayaran Order (Menit)'),
          findsOneWidget,
        );

        expect(find.textContaining('Komisi Tiket'), findsNothing);
        expect(find.textContaining('Biaya Layanan Tetap'), findsNothing);
        expect(find.textContaining('5%'), findsNothing);
        expect(find.textContaining('Rp 5.000'), findsNothing);
        expect(
          find.textContaining('Riwayat Penyesuaian Tarif Komisi'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'admin dapat memperbarui batas waktu pembayaran order tanpa dialog tarif komisi',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeAdminSettingsService();
      await tester.pumpWidget(
        _wrapWithAuth(AdminSettingsScreen(service: service)),
      );
      await tester.pumpAndSettle();

      final timeoutField = find.widgetWithText(
        TextFormField,
        'Batas Waktu Pembayaran Order (Menit)',
      );
      await tester.enterText(timeoutField, '90');

      final saveButton = find.text('Simpan Pengaturan');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(find.text('Konfirmasi Perubahan Tarif Komisi'), findsNothing);
      expect(service.savedUpdates, hasLength(1));
      expect(service.savedUpdates.single.orderPaymentTimeoutMinutes, 90);
      expect(
        find.text('Pengaturan platform berhasil disimpan.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gagal memuat pengaturan menampilkan state error dengan tombol coba lagi tanpa crash',
    (tester) async {
      final service = _FakeAdminSettingsService(failOnce: true);
      await tester.pumpWidget(
        _wrapWithAuth(AdminSettingsScreen(service: service)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal memuat pengaturan'), findsOneWidget);
      expect(find.textContaining('Koneksi terputus sementara'), findsOneWidget);

      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Konfigurasi Order & Biaya Sistem'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
