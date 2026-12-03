/// Admin platform settings service implementation (PRD Section 6.10, FR-102).
library;

import 'package:flutter/foundation.dart';

import '../../core/config/app_config.dart';
import '../../core/config/app_environment.dart';
import '../../core/network/api_client.dart';
import '../../models/admin/admin_settings_model.dart';
import 'admin_audit_log_service.dart';

/// Nilai default batas waktu pembayaran order bila `platform_settings` belum
/// memuat key terkait.
const int kDefaultOrderPaymentTimeoutMinutes = 120;

/// `platform_settings.value` bertipe JSONB; sebagian data dapat tersimpan
/// sebagai `{ "value": ... }`. Kembalikan nilai sebenarnya.
Object? _unwrapSettingValue(Object? value) {
  if (value is Map && value.containsKey('value')) return value['value'];
  return value;
}

String _readString(
  Map<String, dynamic> json,
  List<String> keys,
  String fallback,
) {
  for (final key in keys) {
    final value = _unwrapSettingValue(json[key]);
    if (value == null) continue;
    final text = value.toString().trim();
    if (text.isNotEmpty) return text;
  }
  return fallback;
}

int _readInt(Map<String, dynamic> json, List<String> keys, int fallback) {
  for (final key in keys) {
    final value = _unwrapSettingValue(json[key]);
    if (value is num) return value.toInt();
    if (value is String) {
      final parsed = int.tryParse(value.trim());
      if (parsed != null) return parsed;
    }
  }
  return fallback;
}

/// Mengubah map `settings` dari `GET /api/admin/settings` menjadi model.
///
/// Key tarif lama (`ticket_commission_rate`, `fixed_service_fee`) diabaikan
/// karena biaya admin ditetapkan oleh sistem (10% dari subtotal).
PlatformSettingsModel parsePlatformSettings(Map<String, dynamic> settings) {
  return PlatformSettingsModel(
    platformName: _readString(
      settings,
      const ['platform_name', 'platformName'],
      'E-Ticket Event Platform',
    ),
    contactEmail: _readString(
      settings,
      const ['support_email', 'contact_email', 'contactEmail'],
      '',
    ),
    contactPhone: _readString(
      settings,
      const ['contact_phone', 'contactPhone'],
      '',
    ),
    orderPaymentTimeoutMinutes: _readInt(
      settings,
      const ['order_payment_timeout_minutes', 'orderPaymentTimeoutMinutes'],
      kDefaultOrderPaymentTimeoutMinutes,
    ),
    termsOfServiceUrl: _readString(
      settings,
      const ['terms_of_service_url', 'termsOfServiceUrl'],
      '',
    ),
    privacyPolicyUrl: _readString(
      settings,
      const ['privacy_policy_url', 'privacyPolicyUrl'],
      '',
    ),
    refundPolicySummary: _readString(
      settings,
      const ['refund_policy_summary', 'refundPolicySummary'],
      '',
    ),
    lastUpdatedAt: DateTime.tryParse(
          _readString(
            settings,
            const ['updated_at', 'last_updated_at', 'lastUpdatedAt'],
            '',
          ),
        ) ??
        DateTime.now(),
    lastUpdatedBy: _readString(
      settings,
      const ['updated_by', 'last_updated_by', 'lastUpdatedBy'],
      'Admin Platform',
    ),
  );
}

class AdminSettingsService {
  AdminSettingsService._internal();
  @visibleForTesting
  AdminSettingsService.forTesting();
  static final AdminSettingsService instance = AdminSettingsService._internal();
  factory AdminSettingsService() => instance;

  final AdminAuditLogService _auditLogService = AdminAuditLogService.instance;

  PlatformSettingsModel _settings = PlatformSettingsModel(
    platformName: 'E-Ticket Event Platform',
    contactEmail: 'support@eventplatform.id',
    contactPhone: '+62 812-3456-7890',
    orderPaymentTimeoutMinutes: 120, // 2 jam
    termsOfServiceUrl: 'https://eventplatform.id/terms',
    privacyPolicyUrl: 'https://eventplatform.id/privacy',
    refundPolicySummary: 'Pengembalian dana diproses oleh penyelenggara sesuai kebijakan tiap event sebelum batas waktu H-3.',
    lastUpdatedAt: DateTime.now().subtract(const Duration(days: 7)),
    lastUpdatedBy: 'Super Admin',
  );

  /// Retrieves current platform settings.
  ///
  /// Mode API membaca `settings` dari `GET /api/admin/settings`.
  Future<PlatformSettingsModel> getSettings() async {
    if (!AppConfig.mockMode && !AppEnvironment.isTestEnvironment) {
      final response = await ApiClient().get('/admin/settings');
      final settings = response['settings'];
      if (settings is! Map<String, dynamic>) {
        throw const FormatException(
          'Respons /admin/settings tidak memuat objek settings.',
        );
      }
      _settings = parsePlatformSettings(settings);
      return _settings;
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return _settings;
  }

  /// Updates platform settings and records audit log (FR-102).
  ///
  /// Mode API menulis setiap key yang berubah ke `PUT /api/admin/settings/:key`
  /// lalu membaca ulang dari database. Kegagalan API diteruskan ke pemanggil
  /// (tidak lagi ditelan) agar UI tidak melaporkan "berhasil" palsu.
  Future<bool> updateSettings(
    PlatformSettingsModel newSettings, {
    required String actorId,
    required String actorName,
    String? reason,
  }) async {
    if (!AppConfig.mockMode && !AppEnvironment.isTestEnvironment) {
      final updates = <String, Object?>{
        if (_settings.platformName != newSettings.platformName)
          'platform_name': newSettings.platformName,
        if (_settings.contactEmail != newSettings.contactEmail)
          'support_email': newSettings.contactEmail,
        if (_settings.contactPhone != newSettings.contactPhone)
          'contact_phone': newSettings.contactPhone,
        if (_settings.orderPaymentTimeoutMinutes !=
            newSettings.orderPaymentTimeoutMinutes)
          'order_payment_timeout_minutes':
              newSettings.orderPaymentTimeoutMinutes,
        if (_settings.refundPolicySummary != newSettings.refundPolicySummary)
          'refund_policy_summary': newSettings.refundPolicySummary,
      };

      for (final entry in updates.entries) {
        await ApiClient().put(
          '/admin/settings/${entry.key}',
          body: {'value': entry.value, 'reason': reason},
        );
      }

      // Audit log ditulis backend; baca ulang agar UI menampilkan
      // data database yang sebenarnya.
      await getSettings();
      _settings = _settings.copyWith(
        lastUpdatedAt: DateTime.now(),
        lastUpdatedBy: actorName,
      );
      return true;
    }

    await Future<void>.delayed(const Duration(milliseconds: 200));

    await _auditLogService.logAction(
      actorId: actorId,
      actorName: actorName,
      action: 'SETTINGS_UPDATED',
      entityType: 'SETTINGS',
      entityId: 'global-settings',
      details: 'Memperbarui informasi dan kebijakan platform.',
    );

    _settings = newSettings.copyWith(
      lastUpdatedAt: DateTime.now(),
      lastUpdatedBy: actorName,
    );

    return true;
  }
}

