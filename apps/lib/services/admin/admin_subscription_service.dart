/// Admin subscription management service (PRD Section 6.6, FR-79).
library;

import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../core/config/app_environment.dart';
import '../../core/network/api_client.dart';
import '../../models/admin/admin_subscription_model.dart';
import '../mock/admin_demo_fixtures.dart';
import 'admin_audit_log_service.dart';

class AdminSubscriptionService {
  AdminSubscriptionService._internal()
    : _apiClient = null,
      _forceApiForTesting = false;

  @visibleForTesting
  AdminSubscriptionService.forTesting({ApiClient? apiClient})
    : _apiClient = apiClient,
      _forceApiForTesting = apiClient != null;

  static final AdminSubscriptionService instance =
      AdminSubscriptionService._internal();
  factory AdminSubscriptionService() => instance;

  final AdminAuditLogService _auditLogService = AdminAuditLogService.instance;
  final ApiClient? _apiClient;
  final bool _forceApiForTesting;

  bool get _useApi =>
      _forceApiForTesting ||
      (!AppConfig.mockMode && !AppEnvironment.isTestEnvironment);

  ApiClient get _client => _apiClient ?? ApiClient();

  late final List<AdminSubscriptionModel> _subscriptions =
      AppEnvironment.compileDemoFixtures
          ? AdminDemoFixtures.seedSubscriptions()
          : <AdminSubscriptionModel>[];

  /// Lists organizer subscriptions with optional filters.
  Future<List<AdminSubscriptionModel>> getSubscriptions({
    String? planFilter,
    String? statusFilter,
    String? searchQuery,
  }) async {
    if (_useApi) {
      final queryParams = <String, dynamic>{};
      if (planFilter != null && planFilter.isNotEmpty && planFilter != 'ALL') {
        queryParams['plan_id'] = planFilter;
      }
      if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'ALL') {
        queryParams['status'] = statusFilter;
      }
      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        queryParams['search'] = searchQuery.trim();
      }
      final response = await _client.get(
        '/admin/subscriptions',
        query: queryParams.isEmpty ? null : queryParams,
      );
      final list = (response['subscriptions'] ?? response['data']) as List<dynamic>?;
      if (list != null) {
        return list
            .whereType<Map<String, dynamic>>()
            .map(AdminSubscriptionModel.fromJson)
            .toList(growable: false);
      }
      return const <AdminSubscriptionModel>[];
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
    List<AdminSubscriptionModel> result = List.from(_subscriptions);

    if (planFilter != null && planFilter.isNotEmpty && planFilter != 'ALL') {
      result = result.where((s) => s.planId == planFilter).toList();
    }

    if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'ALL') {
      result = result.where((s) => s.status == statusFilter).toList();
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.toLowerCase().trim();
      result = result.where((s) {
        return s.organizerName.toLowerCase().contains(q) ||
            s.organizerEmail.toLowerCase().contains(q) ||
            s.planName.toLowerCase().contains(q) ||
            s.id.toLowerCase().contains(q);
      }).toList();
    }

    return result;
  }

  /// Suspends an organizer subscription administratively (FR-79, FR-104).
  Future<bool> suspendSubscription(
    String subscriptionId, {
    required String reason,
    required String actorId,
    required String actorName,
  }) async {
    if (_useApi) {
      final response = await _client.put(
        '/admin/subscriptions/$subscriptionId/status',
        body: <String, dynamic>{'status': 'SUSPENDED', 'reason': reason},
      );
      return response['success'] != false;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final index = _subscriptions.indexWhere((s) => s.id == subscriptionId);
    if (index != -1) {
      final current = _subscriptions[index];
      final now = DateTime.now();
      _subscriptions[index] = current.copyWith(
        status: 'SUSPENDED',
        autoRenew: false,
        changeHistory: <SubscriptionChangeEvent>[
          SubscriptionChangeEvent(
            fromPlan: current.planName,
            toPlan: current.planName,
            changedAt: now,
            reason: 'Ditangguhkan oleh admin: $reason',
          ),
          ...current.changeHistory,
        ],
      );

      await _auditLogService.logAction(
        actorId: actorId,
        actorName: actorName,
        action: 'SUBSCRIPTION_SUSPENDED',
        entityType: 'SUBSCRIPTION',
        entityId: subscriptionId,
        reason: reason,
        details: 'Menangguhkan langganan organizer ${current.organizerName}.',
      );

      return true;
    }
    return false;
  }

  /// Reactivates an organizer subscription (FR-79).
  Future<bool> activateSubscription(
    String subscriptionId, {
    required String actorId,
    required String actorName,
  }) async {
    if (_useApi) {
      final response = await _client.put(
        '/admin/subscriptions/$subscriptionId/status',
        body: const <String, dynamic>{
          'status': 'ACTIVE',
          'reason': 'Diaktifkan kembali oleh admin',
        },
      );
      return response['success'] != false;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final index = _subscriptions.indexWhere((s) => s.id == subscriptionId);
    if (index != -1) {
      final current = _subscriptions[index];
      final now = DateTime.now();
      _subscriptions[index] = current.copyWith(
        status: 'ACTIVE',
        changeHistory: <SubscriptionChangeEvent>[
          SubscriptionChangeEvent(
            fromPlan: current.planName,
            toPlan: current.planName,
            changedAt: now,
            reason: 'Diaktifkan kembali oleh admin',
          ),
          ...current.changeHistory,
        ],
      );

      await _auditLogService.logAction(
        actorId: actorId,
        actorName: actorName,
        action: 'SUBSCRIPTION_ACTIVATED',
        entityType: 'SUBSCRIPTION',
        entityId: subscriptionId,
        details: 'Mengaktifkan kembali langganan ${current.organizerName}.',
      );

      return true;
    }
    return false;
  }

  /// Extends active days administratively (FR-79).
  Future<bool> extendSubscription(
    String subscriptionId,
    int additionalDays, {
    required String reason,
    required String actorId,
    required String actorName,
  }) async {
    if (_useApi) {
      final response = await _client.post(
        '/admin/subscriptions/$subscriptionId/extend',
        body: <String, dynamic>{'days': additionalDays, 'reason': reason},
      );
      return response['success'] != false;
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final index = _subscriptions.indexWhere((s) => s.id == subscriptionId);
    if (index != -1) {
      final current = _subscriptions[index];
      final now = DateTime.now();
      final baseEnd = current.endDate.isAfter(now) ? current.endDate : now;
      final newEnd = baseEnd.add(Duration(days: additionalDays));
      _subscriptions[index] = current.copyWith(
        status: 'ACTIVE',
        endDate: newEnd,
        changeHistory: <SubscriptionChangeEvent>[
          SubscriptionChangeEvent(
            fromPlan: current.planName,
            toPlan: current.planName,
            changedAt: now,
            reason: 'Perpanjang masa aktif $additionalDays hari: $reason',
          ),
          ...current.changeHistory,
        ],
      );

      await _auditLogService.logAction(
        actorId: actorId,
        actorName: actorName,
        action: 'SUBSCRIPTION_EXTENDED',
        entityType: 'SUBSCRIPTION',
        entityId: subscriptionId,
        reason: reason,
        details: 'Menambah masa aktif $additionalDays hari untuk ${current.organizerName}.',
      );

      return true;
    }
    return false;
  }
}

