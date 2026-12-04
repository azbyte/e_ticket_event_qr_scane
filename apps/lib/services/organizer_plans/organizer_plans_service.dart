/// Organizer packages and subscription management service (PRD section 4.11, FR-76–79).
/// Organizer packages and subscription management service (PRD section 4.11, FR-76..79).
///
/// Provides plan overview, tier quotas/limits, subscription status tracking,
/// simulated VA subscription checkout, and transaction payment history.
library;

import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../core/config/app_environment.dart';
import '../../core/network/api_client.dart';
import '../mock/organizer_plan_demo_fixtures.dart';

double _toDouble(Object? value, [double fallback = 0.0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

int _toInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

DateTime _parseStartDate(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '') ?? DateTime.now();

DateTime _parseEndDate(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '') ??
    DateTime.now().add(const Duration(days: 30));

String _formatCurrency(double amount) {
  final whole = amount.truncate().toString().replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]}.',
  );
  final cents = (amount - amount.truncate()).abs().toStringAsFixed(2).substring(2);
  return 'Rp $whole${cents == '00' ? '' : ',$cents'}';
}

String _featureLabel(String key) {
  const knownLabels = <String, String>{
    'has_advanced_reports': 'Laporan lanjutan',
    'has_export_attendees': 'Ekspor data peserta',
    'has_custom_branding': 'Kustomisasi branding',
    'has_analytics': 'Analitik dan grafik',
  };
  final known = knownLabels[key.toLowerCase()];
  if (known != null) return known;
  final readable = key
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .replaceFirst(RegExp(r'^has\s*'), '')
      .trim();
  return readable
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}

class OrganizerPlanModel {
  static const String billingModeDuration = 'duration';
  static const String billingModeEventQuota = 'event_quota';

  final String id;
  final String name;
  final String badge;
  final String description;
  final double price;
  final String billingMode;
  final int durationValue;
  final String durationUnit;
  final int? eventsQuota;
  final List<String> features;
  final int maxActiveEvents;
  final int maxTicketsPerEvent;
  final int maxStaffPerEvent;
  final bool allowExport;
  final bool allowCustomBranding;
  final bool isCurrent;

  const OrganizerPlanModel({
    required this.id,
    required this.name,
    required this.badge,
    this.description = '',
    required this.price,
    this.billingMode = billingModeDuration,
    this.durationValue = 1,
    this.durationUnit = 'month',
    this.eventsQuota,
    required this.features,
    required this.maxActiveEvents,
    required this.maxTicketsPerEvent,
    this.maxStaffPerEvent = 0,
    required this.allowExport,
    required this.allowCustomBranding,
    this.isCurrent = false,
  });

  /// Paket dibatasi jumlah event yang dapat dibuat (bukan masa aktif).
  bool get isEventQuotaBased => billingMode == billingModeEventQuota;

  String get durationLabel {
    final unit = switch (durationUnit.toLowerCase()) {
      'day' => 'hari',
      'week' => 'minggu',
      'year' => 'tahun',
      _ => 'bulan',
    };
    return '$durationValue $unit';
  }

  /// Badge jenis paket yang ditampilkan pada kartu paket.
  String get billingModeLabel => isEventQuotaBased
      ? 'PAKET BERBASIS KUOTA EVENT'
      : 'PAKET BERBASIS WAKTU';

  /// Batas utama paket: masa aktif atau kuota event.
  String get limitLabel => isEventQuotaBased
      ? 'Kuota: ${eventsQuota ?? 0} event'
      : 'Masa aktif: $durationLabel';

  /// Harga beserta satuan yang sesuai mekanisme paketnya.
  String get priceDescription {
    if (price <= 0) {
      return isEventQuotaBased ? 'Gratis' : 'Gratis / $durationLabel';
    }
    return isEventQuotaBased
        ? _formatCurrency(price)
        : '${_formatCurrency(price)} / $durationLabel';
  }

  /// Harga ringkas tanpa satuan, dipakai pada kartu paket.
  String get priceLabel => price <= 0 ? 'Gratis' : _formatCurrency(price);

  factory OrganizerPlanModel.fromJson(Map<String, dynamic> p) {
    final rawFeatures = p['features'];
    final featuresMap = rawFeatures is Map
        ? Map<String, dynamic>.from(rawFeatures)
        : const <String, dynamic>{};
    final billingMode =
        p['billing_mode']?.toString().toLowerCase() ?? billingModeDuration;
    final isQuotaBased = billingMode == billingModeEventQuota;
    final eventsQuota = p['events_quota'] == null
        ? null
        : _toInt(p['events_quota']);
    final featureList = <String>[];
    // Batas utama paket ditampilkan terpisah pada kartu, sehingga daftar fitur
    // hanya memuat batas pendukung agar tidak tampil ganda.
    if (!isQuotaBased && p['max_active_events'] != null) {
      featureList.add('Hingga ${p['max_active_events']} event aktif');
    }
    if (p['max_tickets_per_event'] != null) {
      featureList.add('Maksimal ${p['max_tickets_per_event']} tiket/event');
    }
    if (p['max_staff_per_event'] != null) {
      featureList.add('Maksimal ${p['max_staff_per_event']} staf/event');
    }
    for (final e in featuresMap.entries) {
      if (e.value == true) {
        featureList.add(_featureLabel(e.key));
      } else if (e.value is String || e.value is num) {
        final value = e.value.toString().trim();
        if (value.isNotEmpty) {
          featureList.add('${_featureLabel(e.key)}: $value');
        }
      }
    }
    final price = _toDouble(p['price'], _toDouble(p['price_monthly']));
    final isFree = p['is_free'] == true;
    final rawDesc = p['description']?.toString().trim() ?? '';
    return OrganizerPlanModel(
      id: p['id']?.toString() ?? '',
      name: p['name']?.toString() ?? '',
      badge: isFree ? 'Dasar' : 'Pro',
      description: rawDesc,
      price: price,
      billingMode: billingMode,
      durationValue: _toInt(p['duration_value'], 1),
      durationUnit: p['duration_unit']?.toString().toLowerCase() ?? 'month',
      eventsQuota: eventsQuota,
      features: featureList,
      maxActiveEvents: _toInt(p['max_active_events'], 1),
      maxTicketsPerEvent: _toInt(p['max_tickets_per_event'], 100),
      maxStaffPerEvent: _toInt(p['max_staff_per_event']),
      allowExport: featuresMap['has_export_attendees'] == true,
      allowCustomBranding: featuresMap['has_custom_branding'] == true,
    );
  }
}

class SubscriptionPaymentModel {
  final String id;
  final String subscriptionId;
  final String invoiceNumber;
  final String planName;
  final double amount;
  final String paymentMethod;
  final String status; // 'pending', 'paid', 'failed', 'expired', 'cancelled'
  final String? paymentReference;
  final String? virtualAccountNumber;
  final String? vaBank;
  final DateTime? paidAt;
  final DateTime? expiresAt;
  final DateTime? createdAt;
  final String? subscriptionStatus;

  const SubscriptionPaymentModel({
    required this.id,
    required this.subscriptionId,
    required this.invoiceNumber,
    required this.planName,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    this.paymentReference,
    this.virtualAccountNumber,
    this.vaBank,
    this.paidAt,
    this.expiresAt,
    this.createdAt,
    this.subscriptionStatus,
  });

  factory SubscriptionPaymentModel.fromJson(Map<String, dynamic> json) {
    final invoice = json['invoice_number']?.toString() ??
        json['invoiceNumber']?.toString() ??
        'INV-${json['id'] ?? ''}';
    final ref = json['payment_reference']?.toString() ??
        json['paymentReference']?.toString();
    return SubscriptionPaymentModel(
      id: json['id']?.toString() ?? '',
      subscriptionId: json['subscription_id']?.toString() ??
          json['subscriptionId']?.toString() ??
          '',
      invoiceNumber: invoice,
      planName: json['plan_name']?.toString() ??
          json['planName']?.toString() ??
          'Paket Langganan',
      amount: _toDouble(json['amount']),
      paymentMethod: json['payment_method']?.toString() ??
          json['paymentMethod']?.toString() ??
          'Virtual Account (Simulasi)',
      status: (json['status'] ?? 'pending').toString().toLowerCase(),
      paymentReference: ref,
      virtualAccountNumber: json['virtual_account_number']?.toString() ??
          json['virtualAccountNumber']?.toString(),
      vaBank: json['va_bank']?.toString() ??
          json['vaBank']?.toString() ??
          'Simulasi Virtual Account',
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'].toString())
          : null,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      subscriptionStatus: json['subscription_status']?.toString().toLowerCase(),
    );
  }
}

class OrganizerSubscriptionModel {
  final String id;
  final String organizerId;
  final String planId;
  final String planName;
  final String status; // 'active', 'pending_payment', 'expired', 'suspended', 'cancelled'
  final String billingMode;
  final DateTime startDate;
  final DateTime endDate;
  final int? eventsQuota;
  final int eventsUsed;
  final bool autoRenew;
  final OrganizerPlanModel? planDetails;
  final SubscriptionPaymentModel? latestPayment;
  final SubscriptionPaymentModel? pendingPayment;

  const OrganizerSubscriptionModel({
    required this.id,
    required this.organizerId,
    required this.planId,
    required this.planName,
    required this.status,
    this.billingMode = OrganizerPlanModel.billingModeDuration,
    required this.startDate,
    required this.endDate,
    this.eventsQuota,
    this.eventsUsed = 0,
    this.autoRenew = true,
    this.planDetails,
    this.latestPayment,
    this.pendingPayment,
  });

  /// Langganan dibatasi kuota jumlah event (bukan masa aktif).
  bool get isEventQuotaBased =>
      billingMode == OrganizerPlanModel.billingModeEventQuota ||
      planDetails?.isEventQuotaBased == true;

  int get quota => eventsQuota ?? 0;

  int get eventsRemaining {
    final remaining = quota - eventsUsed;
    return remaining > 0 ? remaining : 0;
  }

  factory OrganizerSubscriptionModel.fromJson(Map<String, dynamic> s) {
    final planObj = s['plan'];
    final planDetails = planObj is Map
        ? OrganizerPlanModel.fromJson(Map<String, dynamic>.from(planObj))
        : null;
    final resolvedPlanName = (planObj is Map ? planObj['name']?.toString() : null) ??
        s['plan_name']?.toString() ??
        s['planName']?.toString() ??
        'Paket';

    final startsAt = s['starts_at']?.toString() ??
        s['start_date']?.toString() ??
        s['startDate']?.toString() ??
        '';
    final endsAt = s['ends_at']?.toString() ??
        s['expires_at']?.toString() ??
        s['end_date']?.toString() ??
        s['endDate']?.toString() ??
        '';

    final rawLatest = s['latest_payment'];
    final rawPending = s['pending_payment'];
    final billingMode = s['billing_mode']?.toString().toLowerCase() ??
        planDetails?.billingMode ??
        OrganizerPlanModel.billingModeDuration;

    return OrganizerSubscriptionModel(
      id: s['id']?.toString() ?? '',
      organizerId: s['organizer_id']?.toString() ??
          s['organizerId']?.toString() ??
          s['user_id']?.toString() ??
          '',
      planId: s['plan_id']?.toString() ?? s['planId']?.toString() ?? '',
      planName: resolvedPlanName,
      status: (s['status'] ?? 'active').toString().toLowerCase(),
      billingMode: billingMode,
      startDate: _parseStartDate(startsAt),
      endDate: _parseEndDate(endsAt),
      eventsQuota: s['events_quota'] == null
          ? planDetails?.eventsQuota
          : _toInt(s['events_quota']),
      eventsUsed: _toInt(s['events_used']),
      autoRenew: s['auto_renew'] == true || s['autoRenew'] == true,
      planDetails: planDetails,
      latestPayment: rawLatest is Map
          ? SubscriptionPaymentModel.fromJson(
              Map<String, dynamic>.from(rawLatest),
            )
          : null,
      pendingPayment: rawPending is Map
          ? SubscriptionPaymentModel.fromJson(
              Map<String, dynamic>.from(rawPending),
            )
          : null,
    );
  }

  OrganizerSubscriptionModel copyWith({
    String? id,
    String? planId,
    String? planName,
    String? status,
    String? billingMode,
    DateTime? startDate,
    DateTime? endDate,
    int? eventsQuota,
    int? eventsUsed,
    bool? autoRenew,
    OrganizerPlanModel? planDetails,
    SubscriptionPaymentModel? latestPayment,
    SubscriptionPaymentModel? pendingPayment,
    bool clearPendingPayment = false,
  }) {
    return OrganizerSubscriptionModel(
      id: id ?? this.id,
      organizerId: organizerId,
      planId: planId ?? this.planId,
      planName: planName ?? this.planName,
      status: status ?? this.status,
      billingMode: billingMode ?? this.billingMode,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      eventsQuota: eventsQuota ?? this.eventsQuota,
      eventsUsed: eventsUsed ?? this.eventsUsed,
      autoRenew: autoRenew ?? this.autoRenew,
      planDetails: planDetails ?? this.planDetails,
      latestPayment: latestPayment ?? this.latestPayment,
      pendingPayment:
          clearPendingPayment ? null : (pendingPayment ?? this.pendingPayment),
    );
  }

  int get remainingDays => endDate.difference(DateTime.now()).inDays;
}
/// Pemakaian kuota pembuatan event Organizer.
///
/// Dipakai untuk menampilkan sisa kuota, termasuk saat Organizer belum memiliki
/// langganan (tier gratis dengan batas 100 event).
class OrganizerQuotaUsageModel {
  final String billingMode;
  final String planName;
  final int? eventsQuota;
  final int eventsUsed;
  final int? eventsRemaining;
  final bool isFreeTier;
  final bool unlimited;

  const OrganizerQuotaUsageModel({
    this.billingMode = OrganizerPlanModel.billingModeDuration,
    this.planName = '',
    this.eventsQuota,
    this.eventsUsed = 0,
    this.eventsRemaining,
    this.isFreeTier = false,
    this.unlimited = false,
  });

  bool get isEventQuotaBased =>
      billingMode == OrganizerPlanModel.billingModeEventQuota;

  factory OrganizerQuotaUsageModel.fromJson(Map<String, dynamic> json) {
    final quota = json['events_quota'];
    final remaining = json['events_remaining'];
    return OrganizerQuotaUsageModel(
      billingMode: json['billing_mode']?.toString().toLowerCase() ??
          OrganizerPlanModel.billingModeDuration,
      planName: json['plan_name']?.toString() ?? '',
      eventsQuota: quota == null ? null : _toInt(quota),
      eventsUsed: _toInt(json['events_used']),
      eventsRemaining: remaining == null ? null : _toInt(remaining),
      isFreeTier: json['is_free_tier'] == true,
      unlimited: json['unlimited'] == true,
    );
  }
}



class PlanTransactionModel {
  final String id;
  final String subscriptionId;
  final String invoiceNumber;
  final String planName;
  final double amount;
  final String paymentMethod;
  final String status; // 'paid', 'success', 'pending', 'failed', 'expired', 'cancelled'
  final DateTime transactionDate;
  final String? virtualAccountNumber;
  final String? vaBank;
  final DateTime? expiresAt;

  const PlanTransactionModel({
    required this.id,
    this.subscriptionId = '',
    required this.invoiceNumber,
    required this.planName,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    required this.transactionDate,
    this.virtualAccountNumber,
    this.vaBank,
    this.expiresAt,
  });

  bool get isPayable => status == 'pending' || status == 'failed';

  factory PlanTransactionModel.fromJson(Map<String, dynamic> p) {
    final rawDate = p['paid_at']?.toString() ??
        p['created_at']?.toString() ??
        p['transactionDate']?.toString() ??
        '';
    final rawPlan = p['plan'];
    final resolvedPlanName =
        p['plan_name']?.toString() ??
        p['planName']?.toString() ??
        (rawPlan is Map ? rawPlan['name']?.toString() : null) ??
        'Paket Langganan';
    final rawMethod =
        p['payment_method']?.toString() ??
        p['paymentMethod']?.toString() ??
        p['method']?.toString();
    final resolvedMethod =
        (rawMethod == null ||
            rawMethod.isEmpty ||
            rawMethod == 'SIMULATED_VIRTUAL_ACCOUNT')
        ? 'Virtual Account (Simulasi)'
        : rawMethod == 'FREE'
        ? 'Gratis (Aktivasi Langsung)'
        : rawMethod;
    return PlanTransactionModel(
      id: p['id']?.toString() ?? '',
      subscriptionId: p['subscription_id']?.toString() ?? '',
      invoiceNumber: p['invoice_number']?.toString() ?? 'INV-${p['id'] ?? ''}',
      planName: resolvedPlanName,
      amount: _toDouble(p['amount']),
      paymentMethod: resolvedMethod,
      status: (p['status'] ?? 'pending').toString().toLowerCase(),
      transactionDate: DateTime.tryParse(rawDate) ?? DateTime.now(),
      virtualAccountNumber: p['virtual_account_number']?.toString(),
      vaBank: p['va_bank']?.toString(),
      expiresAt: p['expires_at'] != null
          ? DateTime.tryParse(p['expires_at'].toString())
          : null,
    );
  }
}

class SubscribePlanResult {
  final OrganizerSubscriptionModel? subscription;
  final SubscriptionPaymentModel? payment;
  final String paymentStatus; // 'paid' | 'pending_payment'

  const SubscribePlanResult({
    this.subscription,
    this.payment,
    required this.paymentStatus,
  });

  bool get requiresPayment =>
      paymentStatus == 'pending_payment' && payment != null;
}

class SubscriptionSimulationResult {
  final SubscriptionPaymentModel payment;
  final OrganizerSubscriptionModel? subscription;

  const SubscriptionSimulationResult({
    required this.payment,
    this.subscription,
  });
}

class OrganizerPlansService {
  OrganizerPlansService._internal()
    : _apiClient = null,
      _forceApiForTesting = false;

  @visibleForTesting
  OrganizerPlansService.forTesting({ApiClient? apiClient})
    : _apiClient = apiClient,
      _forceApiForTesting = apiClient != null;

  static final OrganizerPlansService instance =
      OrganizerPlansService._internal();
  factory OrganizerPlansService() => instance;

  final ApiClient? _apiClient;
  final bool _forceApiForTesting;

  bool get _useApi =>
      _forceApiForTesting ||
      (!AppConfig.mockMode && !AppEnvironment.isTestEnvironment);

  ApiClient get _client => _apiClient ?? ApiClient.instance;

  static OrganizerSubscriptionModel? _mockCurrentSubscriptionState;
  static List<PlanTransactionModel>? _mockTransactionsState;
  static final Map<String, String> _mockPendingPlanIds = <String, String>{};

  static List<OrganizerPlanModel> get _availablePlans =>
      AppEnvironment.compileDemoFixtures
          ? OrganizerPlanDemoFixtures.seedAvailablePlans()
          : const <OrganizerPlanModel>[];

  static OrganizerSubscriptionModel get _currentSubscription {
    if (!AppEnvironment.compileDemoFixtures) {
      throw StateError('Mode demo nonaktif pada build rilis.');
    }
    return _mockCurrentSubscriptionState ??=
        OrganizerPlanDemoFixtures.seedCurrentSubscription();
  }

  static set _currentSubscription(OrganizerSubscriptionModel value) {
    if (!AppEnvironment.compileDemoFixtures) return;
    _mockCurrentSubscriptionState = value;
  }

  static List<PlanTransactionModel> get _mockTransactions {
    if (!AppEnvironment.compileDemoFixtures) {
      return const <PlanTransactionModel>[];
    }
    return _mockTransactionsState ??=
        OrganizerPlanDemoFixtures.seedTransactions();
  }

  DateTime _mockEndDate(DateTime start, OrganizerPlanModel plan) {
    // Paket berbasis kuota tidak memakai masa aktif: horizon jauh, bukan batas.
    if (plan.isEventQuotaBased) {
      return DateTime(start.year + 100, start.month, start.day);
    }
    final unit = plan.durationUnit.toLowerCase();
    if (unit == 'day') return start.add(Duration(days: plan.durationValue));
    if (unit == 'week') return start.add(Duration(days: plan.durationValue * 7));
    final monthCount = plan.durationValue * (unit == 'year' ? 12 : 1);
    final firstOfTargetMonth = DateTime(
      start.year,
      start.month + monthCount,
      1,
      start.hour,
      start.minute,
      start.second,
      start.millisecond,
      start.microsecond,
    );
    final lastDay = DateTime(
      firstOfTargetMonth.year,
      firstOfTargetMonth.month + 1,
      0,
    ).day;
    return DateTime(
      firstOfTargetMonth.year,
      firstOfTargetMonth.month,
      start.day > lastDay ? lastDay : start.day,
      start.hour,
      start.minute,
      start.second,
      start.millisecond,
      start.microsecond,
    );
  }

  /// Gets list of all available tiers.
  Future<List<OrganizerPlanModel>> getAvailablePlans() async {
    if (_useApi) {
      final res = await _client.get('/plans');
      final list = res['plans'] as List<dynamic>? ?? const <dynamic>[];
      return list
          .whereType<Map>()
          .map(
            (item) =>
                OrganizerPlanModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(growable: false);
    }

    await Future<void>.delayed(const Duration(milliseconds: 200));
    return List<OrganizerPlanModel>.unmodifiable(_availablePlans);
  }

  /// Gets active or pending subscription for current organizer.
  Future<OrganizerSubscriptionModel?> getCurrentSubscription() async {
    if (_useApi) {
      final res = await _client.get('/subscriptions/me');
      final s = res['subscription'];
      if (s is! Map) return null;
      return OrganizerSubscriptionModel.fromJson(Map<String, dynamic>.from(s));
    }

    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!AppEnvironment.compileDemoFixtures) return null;
    return _currentSubscription;
  }

  /// Pemakaian kuota pembuatan event, termasuk saat belum ada langganan
  /// (tier gratis 100 event). Endpoint yang sama dengan [getCurrentSubscription].
  Future<OrganizerQuotaUsageModel?> getQuotaUsage() async {
    if (_useApi) {
      final res = await _client.get('/subscriptions/me');
      final usage = res['usage'];
      if (usage is Map) {
        return OrganizerQuotaUsageModel.fromJson(
          Map<String, dynamic>.from(usage),
        );
      }
      final s = res['subscription'];
      if (s is! Map) return null;
      final sub = OrganizerSubscriptionModel.fromJson(
        Map<String, dynamic>.from(s),
      );
      return OrganizerQuotaUsageModel(
        billingMode: sub.billingMode,
        planName: sub.planName,
        eventsQuota: sub.eventsQuota,
        eventsUsed: sub.eventsUsed,
        eventsRemaining: sub.eventsRemaining,
      );
    }

    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!AppEnvironment.compileDemoFixtures) return null;
    final sub = _currentSubscription;
    return OrganizerQuotaUsageModel(
      billingMode: sub.billingMode,
      planName: sub.planName,
      eventsQuota: sub.eventsQuota,
      eventsUsed: sub.eventsUsed,
      eventsRemaining: sub.eventsRemaining,
    );
  }

  /// Subscribes or initiates upgrade checkout for a plan.
  Future<SubscribePlanResult> subscribePlan(String newPlanId) async {
    if (_useApi) {
      final res = await _client.post(
        '/subscriptions',
        body: {'planId': newPlanId},
      );
      final rawSub = res['subscription'];
      final rawPay = res['payment'];
      final sub = rawSub is Map
          ? OrganizerSubscriptionModel.fromJson(
              Map<String, dynamic>.from(rawSub),
            )
          : null;
      final pay = rawPay is Map
          ? SubscriptionPaymentModel.fromJson(Map<String, dynamic>.from(rawPay))
          : (sub?.pendingPayment ?? sub?.latestPayment);
      final status = (res['payment_status'] ?? 'pending_payment')
          .toString()
          .toLowerCase();
      return SubscribePlanResult(
        subscription: sub,
        payment: pay,
        paymentStatus: status,
      );
    }

    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!AppEnvironment.compileDemoFixtures) {
      throw StateError('Mode demo nonaktif pada build rilis.');
    }
    final selectedIndex = _availablePlans.indexWhere(
      (plan) => plan.id == newPlanId,
    );
    if (selectedIndex < 0) {
      throw const FormatException('Paket tidak ditemukan.');
    }
    final selected = _availablePlans[selectedIndex];
    final now = DateTime.now();
    final trxId = 'pay-sub-${now.millisecondsSinceEpoch}';
    final invoiceNumber = 'INV-SUB-${now.millisecondsSinceEpoch}';

    if (selected.price <= 0) {
      _currentSubscription = OrganizerSubscriptionModel(
        id: 'sub-${now.millisecondsSinceEpoch}',
        organizerId: 'org-001',
        planId: selected.id,
        planName: selected.name,
        status: 'active',
        billingMode: selected.billingMode,
        startDate: now,
        endDate: _mockEndDate(now, selected),
        eventsQuota: selected.isEventQuotaBased ? selected.eventsQuota : null,
        autoRenew: false,
      );
      final paid = SubscriptionPaymentModel(
        id: trxId,
        subscriptionId: _currentSubscription.id,
        invoiceNumber: invoiceNumber,
        planName: selected.name,
        amount: 0,
        paymentMethod: 'Virtual Account (Simulasi)',
        status: 'paid',
        paidAt: now,
        createdAt: now,
      );
      _mockTransactions.insert(
        0,
        PlanTransactionModel(
          id: trxId,
          subscriptionId: _currentSubscription.id,
          invoiceNumber: invoiceNumber,
          planName: selected.name,
          amount: 0,
          paymentMethod: 'Virtual Account (Simulasi)',
          status: 'paid',
          transactionDate: now,
        ),
      );
      return SubscribePlanResult(
        subscription: _currentSubscription,
        payment: paid,
        paymentStatus: 'paid',
      );
    }

    final vaNumber = '8800${now.millisecondsSinceEpoch.toString().padLeft(12, '0').substring(0, 12)}';
    final expiresAt = now.add(const Duration(hours: 24));
    final pendingPay = SubscriptionPaymentModel(
      id: trxId,
      subscriptionId: 'sub-pending-${now.millisecondsSinceEpoch}',
      invoiceNumber: invoiceNumber,
      planName: selected.name,
      amount: selected.price,
      paymentMethod: 'Virtual Account (Simulasi)',
      status: 'pending',
      paymentReference: 'SUB-$invoiceNumber',
      virtualAccountNumber: vaNumber,
      vaBank: 'Simulasi Virtual Account',
      expiresAt: expiresAt,
      createdAt: now,
      subscriptionStatus: 'pending_payment',
    );
    _mockPendingPlanIds[trxId] = selected.id;
    _currentSubscription = _currentSubscription.copyWith(
      pendingPayment: pendingPay,
    );
    _mockTransactions.insert(
      0,
      PlanTransactionModel(
        id: trxId,
        subscriptionId: pendingPay.subscriptionId,
        invoiceNumber: invoiceNumber,
        planName: selected.name,
        amount: selected.price,
        paymentMethod: 'Virtual Account (Simulasi)',
        status: 'pending',
        transactionDate: now,
        virtualAccountNumber: vaNumber,
        vaBank: 'Simulasi Virtual Account',
        expiresAt: expiresAt,
      ),
    );
    return SubscribePlanResult(
      subscription: _currentSubscription,
      payment: pendingPay,
      paymentStatus: 'pending_payment',
    );
  }

  /// Wrapper kompatibel untuk pemanggil lama.
  Future<bool> changePlan(String newPlanId) async {
    final result = await subscribePlan(newPlanId);
    return result.subscription != null || result.payment != null;
  }

  /// Gets detail of a subscription payment invoice.
  Future<SubscriptionPaymentModel> getSubscriptionPayment(
    String paymentId,
  ) async {
    if (_useApi) {
      final res = await _client.get('/subscriptions/payments/$paymentId');
      final raw = res['payment'];
      if (raw is! Map) {
        throw const FormatException('Detail pembayaran langganan tidak valid.');
      }
      return SubscriptionPaymentModel.fromJson(Map<String, dynamic>.from(raw));
    }

    await Future<void>.delayed(const Duration(milliseconds: 150));
    final trx = _mockTransactions.firstWhere(
      (item) => item.id == paymentId,
      orElse: () => throw const FormatException(
        'Invoice pembayaran langganan tidak ditemukan.',
      ),
    );
    return SubscriptionPaymentModel(
      id: trx.id,
      subscriptionId: trx.subscriptionId,
      invoiceNumber: trx.invoiceNumber,
      planName: trx.planName,
      amount: trx.amount,
      paymentMethod: trx.paymentMethod,
      status: trx.status,
      virtualAccountNumber: trx.virtualAccountNumber ?? '8800123456789000',
      vaBank: trx.vaBank ?? 'Simulasi Virtual Account',
      expiresAt: trx.expiresAt,
      createdAt: trx.transactionDate,
    );
  }

  /// Simulates VA payment completion or failure for a subscription invoice.
  Future<SubscriptionSimulationResult> simulateSubscriptionPayment({
    required String paymentId,
    required bool simulateSuccess,
  }) async {
    if (_useApi) {
      final res = await _client.post(
        '/subscriptions/payments/simulate',
        body: {'payment_id': paymentId, 'simulate_success': simulateSuccess},
      );
      final rawPay = res['payment'];
      if (rawPay is! Map) {
        throw const FormatException('Respons simulasi pembayaran tidak valid.');
      }
      final rawSub = res['subscription'];
      return SubscriptionSimulationResult(
        payment: SubscriptionPaymentModel.fromJson(
          Map<String, dynamic>.from(rawPay),
        ),
        subscription: rawSub is Map
            ? OrganizerSubscriptionModel.fromJson(
                Map<String, dynamic>.from(rawSub),
              )
            : null,
      );
    }

    await Future<void>.delayed(const Duration(milliseconds: 200));
    final trxIdx = _mockTransactions.indexWhere((t) => t.id == paymentId);
    if (trxIdx < 0) {
      throw const FormatException('Invoice pembayaran langganan tidak ditemukan.');
    }
    final oldTrx = _mockTransactions[trxIdx];
    final now = DateTime.now();
    final newStatus = simulateSuccess ? 'paid' : 'failed';

    _mockTransactions[trxIdx] = PlanTransactionModel(
      id: oldTrx.id,
      subscriptionId: oldTrx.subscriptionId,
      invoiceNumber: oldTrx.invoiceNumber,
      planName: oldTrx.planName,
      amount: oldTrx.amount,
      paymentMethod: oldTrx.paymentMethod,
      status: newStatus,
      transactionDate: now,
      virtualAccountNumber: oldTrx.virtualAccountNumber,
      vaBank: oldTrx.vaBank,
      expiresAt: oldTrx.expiresAt,
    );

    if (simulateSuccess) {
      final targetPlanId =
          _mockPendingPlanIds.remove(paymentId) ?? _currentSubscription.planId;
      final targetPlan = _availablePlans.firstWhere(
        (p) => p.id == targetPlanId,
        orElse: () => _availablePlans.first,
      );
      _currentSubscription = OrganizerSubscriptionModel(
        id: oldTrx.subscriptionId.isNotEmpty
            ? oldTrx.subscriptionId
            : _currentSubscription.id,
        organizerId: _currentSubscription.organizerId,
        planId: targetPlan.id,
        planName: targetPlan.name,
        status: 'active',
        billingMode: targetPlan.billingMode,
        startDate: now,
        endDate: _mockEndDate(now, targetPlan),
        eventsQuota: targetPlan.isEventQuotaBased ? targetPlan.eventsQuota : null,
        autoRenew: false,
      );
    } else {
      final failedPay = SubscriptionPaymentModel(
        id: oldTrx.id,
        subscriptionId: oldTrx.subscriptionId,
        invoiceNumber: oldTrx.invoiceNumber,
        planName: oldTrx.planName,
        amount: oldTrx.amount,
        paymentMethod: oldTrx.paymentMethod,
        status: 'failed',
        virtualAccountNumber: oldTrx.virtualAccountNumber,
        vaBank: oldTrx.vaBank,
        expiresAt: oldTrx.expiresAt,
        createdAt: oldTrx.transactionDate,
      );
      _currentSubscription = _currentSubscription.copyWith(
        pendingPayment: failedPay,
      );
    }

    return SubscriptionSimulationResult(
      payment: await getSubscriptionPayment(paymentId),
      subscription: _currentSubscription,
    );
  }

  /// Gets transaction payment history for subscription packages.
  Future<List<PlanTransactionModel>> getTransactionHistory() async {
    if (_useApi) {
      final res = await _client.get('/subscriptions/payments');
      final list = res['payments'] as List<dynamic>? ?? const <dynamic>[];
      return list
          .whereType<Map>()
          .map(
            (item) =>
                PlanTransactionModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(growable: false);
    }

    await Future<void>.delayed(const Duration(milliseconds: 200));
    return List<PlanTransactionModel>.unmodifiable(_mockTransactions);
  }
}
