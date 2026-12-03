import 'package:e_ticket_event_qr_scane/core/errors/app_exception.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/subscription_management_screen.dart';
import 'package:e_ticket_event_qr_scane/models/admin/admin_subscription_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_subscription_service.dart';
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

class _FakeAdminSubscriptionService extends AdminSubscriptionService {
  _FakeAdminSubscriptionService({
    List<AdminSubscriptionModel>? initial,
    this.failLoad = false,
    this.mutationError,
  }) : _items = List<AdminSubscriptionModel>.from(initial ?? _defaultItems()),
       super.forTesting();

  final List<AdminSubscriptionModel> _items;
  bool failLoad;
  Object? mutationError;

  final List<String> actions = <String>[];

  static List<AdminSubscriptionModel> _defaultItems() {
    final now = DateTime.now();
    return <AdminSubscriptionModel>[
      AdminSubscriptionModel(
        id: 'sub-active',
        organizerId: 'org-1',
        organizerName: 'EO Aktif Jaya',
        organizerEmail: 'aktif@example.com',
        planId: 'pkg-pro',
        planName: 'Professional',
        status: 'ACTIVE',
        startDate: now.subtract(const Duration(days: 10)),
        endDate: now.add(const Duration(days: 20)),
        autoRenew: true,
        lastPaymentAmount: 299000,
        lastPaymentDate: now.subtract(const Duration(days: 10)),
        changeHistory: [
          SubscriptionChangeEvent(
            fromPlan: 'Starter (Gratis)',
            toPlan: 'Professional',
            changedAt: now.subtract(const Duration(days: 10)),
            reason: 'Upgrade paket berhasil',
          ),
        ],
        paymentHistory: [
          SubscriptionPaymentRecord(
            invoiceNumber: 'INV-SUB-HISTORY-1',
            amount: 299000,
            paymentMethod: 'Virtual Account (Simulasi)',
            status: 'PAID',
            paidAt: now.subtract(const Duration(days: 10)),
          ),
          SubscriptionPaymentRecord(
            invoiceNumber: 'INV-SUB-HISTORY-FAIL',
            amount: 299000,
            paymentMethod: 'Virtual Account (Simulasi)',
            status: 'FAILED',
            paidAt: now.subtract(const Duration(days: 11)),
          ),
        ],
      ),
      AdminSubscriptionModel(
        id: 'sub-suspended',
        organizerId: 'org-2',
        organizerName: 'EO Tangguh Mandiri',
        organizerEmail: 'tangguh@example.com',
        planId: 'pkg-pro',
        planName: 'Professional',
        status: 'SUSPENDED',
        startDate: now.subtract(const Duration(days: 25)),
        endDate: now.add(const Duration(days: 5)),
        autoRenew: false,
        lastPaymentAmount: 299000,
        lastPaymentDate: now.subtract(const Duration(days: 25)),
      ),
    ];
  }

  @override
  Future<List<AdminSubscriptionModel>> getSubscriptions({
    String? planFilter,
    String? statusFilter,
    String? searchQuery,
  }) async {
    if (failLoad) {
      failLoad = false;
      throw const NetworkException('Gagal mengambil data langganan', statusCode: 500);
    }
    return _items.where((item) {
      if (statusFilter != null && statusFilter != 'ALL' && item.status != statusFilter) {
        return false;
      }
      if (planFilter != null && planFilter != 'ALL' && item.planId != planFilter) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  @override
  Future<bool> suspendSubscription(
    String subscriptionId, {
    required String reason,
    required String actorId,
    required String actorName,
  }) async {
    if (mutationError != null) throw mutationError!;
    actions.add('suspend:$subscriptionId:$reason');
    final idx = _items.indexWhere((e) => e.id == subscriptionId);
    _items[idx] = _items[idx].copyWith(status: 'SUSPENDED', autoRenew: false);
    return true;
  }

  @override
  Future<bool> activateSubscription(
    String subscriptionId, {
    required String actorId,
    required String actorName,
  }) async {
    if (mutationError != null) throw mutationError!;
    actions.add('activate:$subscriptionId');
    final idx = _items.indexWhere((e) => e.id == subscriptionId);
    _items[idx] = _items[idx].copyWith(status: 'ACTIVE');
    return true;
  }

  @override
  Future<bool> extendSubscription(
    String subscriptionId,
    int additionalDays, {
    required String reason,
    required String actorId,
    required String actorName,
  }) async {
    if (mutationError != null) throw mutationError!;
    actions.add('extend:$subscriptionId:$additionalDays:$reason');
    final idx = _items.indexWhere((e) => e.id == subscriptionId);
    _items[idx] = _items[idx].copyWith(
      status: 'ACTIVE',
      endDate: _items[idx].endDate.add(Duration(days: additionalDays)),
    );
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
    'admin dapat menangguhkan, mengaktifkan kembali, dan memperpanjang masa aktif langganan',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeAdminSubscriptionService();
      await tester.pumpWidget(
        _wrapWithAuth(SubscriptionManagementScreen(service: service)),
      );
      await tester.pumpAndSettle();

      // 1. Tangguhkan langganan aktif (validasi alasan wajib)
      await tester.tap(find.text('Tangguhkan'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Tangguhkan'));
      await tester.pumpAndSettle();
      expect(find.text('Alasan penangguhan wajib diisi.'), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        'Verifikasi pembayaran tertunda',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Tangguhkan'));
      await tester.pumpAndSettle();

      expect(
        service.actions,
        contains('suspend:sub-active:Verifikasi pembayaran tertunda'),
      );
      expect(
        find.text('Langganan EO Aktif Jaya ditangguhkan.'),
        findsOneWidget,
      );

      // 2. Aktifkan kembali langganan yang ditangguhkan
      await tester.tap(find.text('Aktifkan').first);
      await tester.pumpAndSettle();

      expect(service.actions, contains('activate:sub-active'));
      expect(
        find.text('Langganan EO Aktif Jaya telah diaktifkan kembali.'),
        findsOneWidget,
      );

      // 3. Perpanjang masa aktif langganan
      await tester.tap(find.byTooltip('Perpanjang Masa Aktif').first);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Perpanjang'));
      await tester.pumpAndSettle();

      expect(
        service.actions,
        contains('extend:sub-active:7:Kompensasi administratif'),
      );
      expect(
        find.text('Masa aktif berhasil diperpanjang 7 hari.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'error saat mutasi dan saat memuat langganan ditangani tanpa unhandled exception',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeAdminSubscriptionService(
        failLoad: true,
        mutationError: const NetworkException(
          'Hanya langganan aktif yang dapat ditangguhkan',
          statusCode: 409,
        ),
      );
      await tester.pumpWidget(
        _wrapWithAuth(SubscriptionManagementScreen(service: service)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal memuat langganan'), findsOneWidget);
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();

      expect(find.text('EO Aktif Jaya'), findsOneWidget);

      await tester.tap(find.text('Tangguhkan'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        ),
        'Alasan uji gagal API',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Tangguhkan'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Gagal menangguhkan langganan: Hanya langganan aktif yang dapat ditangguhkan',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'modal Riwayat menampilkan riwayat perubahan paket dan pembayaran faktur secara akurat',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeAdminSubscriptionService();
      await tester.pumpWidget(
        _wrapWithAuth(SubscriptionManagementScreen(service: service)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Detail & Riwayat').first);
      await tester.pumpAndSettle();

      expect(find.text('Detail Langganan & Riwayat'), findsOneWidget);
      expect(find.text('Starter (Gratis) → Professional'), findsOneWidget);
      expect(find.textContaining('Upgrade paket berhasil'), findsOneWidget);
      expect(find.text('INV-SUB-HISTORY-1'), findsOneWidget);
      expect(find.text('INV-SUB-HISTORY-FAIL'), findsOneWidget);
      expect(find.text('Rp 299.000'), findsWidgets);
      expect(find.textContaining('Lunas'), findsOneWidget);
      expect(find.textContaining('Gagal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
