import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/plans/subscription_screen.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_plans/organizer_plans_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'org-1',
    'name': 'Rina Organizer',
    'email': 'rina@example.com',
    'username': 'rina',
    'role': 'organizer',
  };

  @override
  Future<void> logout() async {}
}

class _FakeOrganizerPlansService extends OrganizerPlansService {
  _FakeOrganizerPlansService({
    OrganizerSubscriptionModel? initialSubscription,
    List<OrganizerPlanModel>? plans,
  }) : _subscription = initialSubscription ??
           OrganizerSubscriptionModel(
             id: 'sub-free-1',
             organizerId: 'org-1',
             planId: 'plan-free',
             planName: 'Starter (Gratis)',
             status: 'active',
             startDate: DateTime(2026, 11, 1),
             endDate: DateTime.now().add(const Duration(days: 20)),
             autoRenew: false,
           ),
       _plans = plans ?? _defaultPlans,
       super.forTesting();

  OrganizerSubscriptionModel? _subscription;
  final List<PlanTransactionModel> _transactions = <PlanTransactionModel>[];
  String? _pendingPlanId;

  final List<OrganizerPlanModel> _plans;

  static const List<OrganizerPlanModel> _defaultPlans =
      <OrganizerPlanModel>[
        OrganizerPlanModel(
          id: 'plan-free',
          name: 'Starter (Gratis)',
          badge: 'Dasar',
          price: 0,
          features: <String>['Hingga 2 event aktif'],
          maxActiveEvents: 2,
          maxTicketsPerEvent: 100,
          allowExport: false,
          allowCustomBranding: false,
        ),
        OrganizerPlanModel(
          id: 'plan-pro',
          name: 'Professional',
          badge: 'Populer',
          price: 299000,
          durationValue: 3,
          durationUnit: 'month',
          features: <String>['Hingga 10 event aktif', 'Ekspor CSV peserta'],
          maxActiveEvents: 10,
          maxTicketsPerEvent: 2000,
          allowExport: true,
          allowCustomBranding: true,
        ),
      ];

  @override
  Future<List<OrganizerPlanModel>> getAvailablePlans() async => _plans;

  @override
  Future<OrganizerSubscriptionModel?> getCurrentSubscription() async =>
      _subscription;

  OrganizerQuotaUsageModel? quotaUsage;

  @override
  Future<OrganizerQuotaUsageModel?> getQuotaUsage() async => quotaUsage;

  @override
  Future<List<PlanTransactionModel>> getTransactionHistory() async =>
      List<PlanTransactionModel>.unmodifiable(_transactions);

  @override
  Future<SubscribePlanResult> subscribePlan(String newPlanId) async {
    final plan = _plans.firstWhere((p) => p.id == newPlanId);
    final now = DateTime.now();
    if (plan.price <= 0) {
      _subscription = OrganizerSubscriptionModel(
        id: 'sub-free-2',
        organizerId: 'org-1',
        planId: plan.id,
        planName: plan.name,
        status: 'active',
        startDate: now,
        endDate: now.add(const Duration(days: 30)),
        autoRenew: false,
      );
      return SubscribePlanResult(
        subscription: _subscription,
        paymentStatus: 'paid',
      );
    }

    _pendingPlanId = plan.id;
    const payId = 'pay-sub-99';
    final pendingPay = SubscriptionPaymentModel(
      id: payId,
      subscriptionId: 'sub-pro-pending',
      invoiceNumber: 'INV-SUB-99',
      planName: plan.name,
      amount: plan.price,
      paymentMethod: 'Virtual Account (Simulasi)',
      status: 'pending',
      virtualAccountNumber: '8800123456789099',
      vaBank: 'Simulasi Virtual Account',
      expiresAt: now.add(const Duration(hours: 24)),
      createdAt: now,
    );
    _subscription = _subscription?.copyWith(pendingPayment: pendingPay);
    _transactions.insert(
      0,
      PlanTransactionModel(
        id: payId,
        subscriptionId: 'sub-pro-pending',
        invoiceNumber: 'INV-SUB-99',
        planName: plan.name,
        amount: plan.price,
        paymentMethod: 'Virtual Account (Simulasi)',
        status: 'pending',
        transactionDate: now,
        virtualAccountNumber: '8800123456789099',
        vaBank: 'Simulasi Virtual Account',
      ),
    );
    return SubscribePlanResult(
      subscription: _subscription,
      payment: pendingPay,
      paymentStatus: 'pending_payment',
    );
  }

  @override
  Future<SubscriptionPaymentModel> getSubscriptionPayment(
    String paymentId,
  ) async {
    final trx = _transactions.firstWhere((t) => t.id == paymentId);
    return SubscriptionPaymentModel(
      id: trx.id,
      subscriptionId: trx.subscriptionId,
      invoiceNumber: trx.invoiceNumber,
      planName: trx.planName,
      amount: trx.amount,
      paymentMethod: trx.paymentMethod,
      status: trx.status,
      virtualAccountNumber: trx.virtualAccountNumber,
      vaBank: trx.vaBank,
    );
  }

  @override
  Future<SubscriptionSimulationResult> simulateSubscriptionPayment({
    required String paymentId,
    required bool simulateSuccess,
  }) async {
    final idx = _transactions.indexWhere((t) => t.id == paymentId);
    final old = _transactions[idx];
    final now = DateTime.now();
    final newStatus = simulateSuccess ? 'paid' : 'failed';
    _transactions[idx] = PlanTransactionModel(
      id: old.id,
      subscriptionId: old.subscriptionId,
      invoiceNumber: old.invoiceNumber,
      planName: old.planName,
      amount: old.amount,
      paymentMethod: old.paymentMethod,
      status: newStatus,
      transactionDate: now,
      virtualAccountNumber: old.virtualAccountNumber,
      vaBank: old.vaBank,
    );

    if (simulateSuccess) {
      final target = _plans.firstWhere((p) => p.id == _pendingPlanId);
      _subscription = OrganizerSubscriptionModel(
        id: old.subscriptionId,
        organizerId: 'org-1',
        planId: target.id,
        planName: target.name,
        status: 'active',
        startDate: now,
        endDate: now.add(const Duration(days: 30)),
        autoRenew: false,
      );
    } else {
      final failedPay = await getSubscriptionPayment(paymentId);
      _subscription = _subscription?.copyWith(pendingPayment: failedPay);
    }

    return SubscriptionSimulationResult(
      payment: await getSubscriptionPayment(paymentId),
      subscription: _subscription,
    );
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
    'pembelian paket berbayar membuka simulasi VA, menangani gagal lalu coba ulang sampai paket aktif',
    (tester) async {
      for (final size in const <Size>[Size(320, 640), Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final service = _FakeOrganizerPlansService();
        await tester.pumpWidget(
          _wrapWithAuth(
            SubscriptionScreen(key: ValueKey<Size>(size), service: service),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Paket Aktif: Starter (Gratis)'), findsOneWidget);
        expect(find.textContaining('Tidak ada penagihan'), findsNothing);

        final chooseButton = find.text('Pilih Paket Ini').first;
        await tester.ensureVisible(chooseButton);
        await tester.tap(chooseButton);
        await tester.pumpAndSettle();

        expect(find.textContaining('Tidak ada penagihan'), findsNothing);
        expect(find.text('Lanjut ke Pembayaran'), findsOneWidget);
        expect(find.textContaining('Rp 299.000 / 3 bulan'), findsWidgets);
        expect(find.textContaining('has_'), findsNothing);
        final cancelButton = find.ancestor(
          of: find.text('Batal'),
          matching: find.byType(OutlinedButton),
        );
        final activateButton = find.ancestor(
          of: find.text('Lanjut ke Pembayaran'),
          matching: find.byType(FilledButton),
        );
        expect(tester.getSize(cancelButton).height, 48);
        expect(
          tester.getSize(cancelButton).width,
          tester.getSize(activateButton).width,
        );
        expect(
          tester.getTopLeft(cancelButton).dy,
          tester.getTopLeft(activateButton).dy,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Lanjut ke Pembayaran'));
        await tester.pumpAndSettle();

        // Berada pada SubscriptionPaymentScreen
        expect(find.text('Pembayaran Paket Langganan'), findsOneWidget);
        expect(find.text('8800123456789099'), findsOneWidget);
        expect(find.text('Rp 299.000'), findsOneWidget);

        // 1. Simulasikan gagal terlebih dahulu -> paket lama tetap aktif, bisa retry
        final failBtn = find.byKey(const Key('subscription-payment-simulate-fail'));
        await tester.ensureVisible(failBtn);
        await tester.tap(failBtn);
        await tester.pumpAndSettle();

        expect(find.text('Pembayaran Gagal'), findsOneWidget);
        final retryBtn = find.byKey(const Key('subscription-payment-retry'));
        await tester.ensureVisible(retryBtn);
        await tester.tap(retryBtn);
        await tester.pumpAndSettle();

        // 2. Setelah retry berhasil -> status Pembayaran Berhasil -> kembali ke SubscriptionScreen
        expect(find.text('Pembayaran Berhasil'), findsOneWidget);
        final doneBtn = find.byKey(const Key('subscription-payment-done'));
        await tester.ensureVisible(doneBtn);
        await tester.tap(doneBtn);
        await tester.pumpAndSettle();

        // Paket aktif kini Professional dan tidak ada pending payment
        expect(find.text('Paket Aktif: Professional'), findsOneWidget);
        expect(
          find.byKey(const Key('subscription-continue-payment')),
          findsNothing,
        );

        // Cek tab Riwayat Transaksi menampilkan invoice berstatus PAID
        await tester.tap(find.text('Riwayat Transaksi'));
        await tester.pumpAndSettle();

        expect(find.textContaining('INV-SUB-99'), findsOneWidget);
        expect(find.text('PAID'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'pembayaran yang tertunda dapat dilanjutkan lewat banner atau Riwayat Transaksi, dan paket gratis aktif langsung',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final pendingPay = SubscriptionPaymentModel(
        id: 'pay-pending-77',
        subscriptionId: 'sub-pro-77',
        invoiceNumber: 'INV-SUB-77',
        planName: 'Professional',
        amount: 299000,
        paymentMethod: 'Virtual Account (Simulasi)',
        status: 'pending',
        virtualAccountNumber: '8800123456789077',
        vaBank: 'Simulasi Virtual Account',
        expiresAt: now.add(const Duration(hours: 24)),
        createdAt: now,
      );
      final service = _FakeOrganizerPlansService(
        initialSubscription: OrganizerSubscriptionModel(
          id: 'sub-pro-77',
          organizerId: 'org-1',
          planId: 'plan-pro',
          planName: 'Professional',
          status: 'pending_payment',
          startDate: now,
          endDate: now.add(const Duration(days: 30)),
          autoRenew: false,
          pendingPayment: pendingPay,
        ),
      );
      service._pendingPlanId = 'plan-pro';
      service._transactions.add(
        PlanTransactionModel(
          id: 'pay-pending-77',
          subscriptionId: 'sub-pro-77',
          invoiceNumber: 'INV-SUB-77',
          planName: 'Professional',
          amount: 299000,
          paymentMethod: 'Virtual Account (Simulasi)',
          status: 'pending',
          transactionDate: now,
          virtualAccountNumber: '8800123456789077',
          vaBank: 'Simulasi Virtual Account',
        ),
      );

      await tester.pumpWidget(
        _wrapWithAuth(SubscriptionScreen(service: service)),
      );
      await tester.pumpAndSettle();

      expect(find.text('MENUNGGU BAYAR'), findsOneWidget);
      expect(
        find.byKey(const Key('subscription-continue-payment')),
        findsOneWidget,
      );

      // Lanjutkan bayar lewat Riwayat Transaksi -> Bayar Sekarang
      await tester.tap(find.text('Riwayat Transaksi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bayar Sekarang'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('subscription-payment-simulate-success')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('subscription-payment-done')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Paket & Fitur'));
      await tester.pumpAndSettle();
      expect(find.text('Paket Aktif: Professional'), findsOneWidget);
      expect(find.text('AKTIF'), findsOneWidget);

      // Pilih paket gratis -> langsung aktif tanpa layar VA
      final freeChoose = find.text('Pilih Paket Ini').first;
      await tester.ensureVisible(freeChoose);
      await tester.tap(freeChoose);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aktifkan Paket'));
      await tester.pumpAndSettle();

      expect(find.text('Paket Aktif: Starter (Gratis)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'kartu paket membedakan mekanisme waktu dan kuota event beserta pemakaian kuota',
    (tester) async {
      for (final size in const <Size>[Size(320, 640), Size(1280, 900)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const plans = <OrganizerPlanModel>[
          OrganizerPlanModel(
            id: 'plan-premium',
            name: 'Premium',
            badge: 'Populer',
            price: 150000,
            durationValue: 3,
            durationUnit: 'month',
            features: <String>['Ekspor data peserta'],
            maxActiveEvents: 5,
            maxTicketsPerEvent: 500,
            allowExport: true,
            allowCustomBranding: false,
          ),
          OrganizerPlanModel(
            id: 'plan-event-pro',
            name: 'Event Pro',
            badge: 'Kuota',
            price: 100000,
            billingMode: OrganizerPlanModel.billingModeEventQuota,
            eventsQuota: 10,
            features: <String>['Ekspor data peserta'],
            maxActiveEvents: 5,
            maxTicketsPerEvent: 500,
            allowExport: true,
            allowCustomBranding: false,
          ),
        ];
        final sub = OrganizerSubscriptionModel(
          id: 'sub-quota-1',
          organizerId: 'org-1',
          planId: 'plan-event-pro',
          planName: 'Event Pro',
          status: 'active',
          billingMode: OrganizerPlanModel.billingModeEventQuota,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2126, 12, 1),
          eventsQuota: 10,
          eventsUsed: 3,
          autoRenew: false,
        );
        final service = _FakeOrganizerPlansService(
          initialSubscription: sub,
          plans: plans,
        );

        await tester.pumpWidget(
          _wrapWithAuth(
            SubscriptionScreen(key: ValueKey<Size>(size), service: service),
          ),
        );
        await tester.pumpAndSettle();

        // Badge jenis paket pada tiap kartu.
        expect(find.text('PAKET BERBASIS WAKTU'), findsOneWidget);
        expect(find.text('PAKET BERBASIS KUOTA EVENT'), findsOneWidget);
        expect(find.text('Masa aktif: 3 bulan'), findsOneWidget);
        expect(find.text('Kuota: 10 event'), findsOneWidget);
        // Manfaat terbaca manusia, bukan key internal.
        expect(find.textContaining('has_'), findsNothing);
        expect(find.textContaining('max_active'), findsNothing);

        // Pemakaian kuota langganan aktif ditampilkan akurat.
        expect(
          find.textContaining('Kuota event terpakai: 3 dari 10'),
          findsOneWidget,
        );
        expect(
          find.textContaining('sisa 7 event'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'tier gratis menampilkan pemakaian kuota 100 event saat belum ada langganan',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeOrganizerPlansService()
        .._subscription = null
        ..quotaUsage = const OrganizerQuotaUsageModel(
          billingMode: OrganizerPlanModel.billingModeEventQuota,
          planName: 'Paket Gratis',
          eventsQuota: 100,
          eventsUsed: 99,
          eventsRemaining: 1,
          isFreeTier: true,
        );

      await tester.pumpWidget(
        _wrapWithAuth(SubscriptionScreen(service: service)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('subscription-free-tier-quota')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Kuota event terpakai: 99 dari 100'),
        findsOneWidget,
      );
      expect(find.textContaining('sisa 1 event'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
