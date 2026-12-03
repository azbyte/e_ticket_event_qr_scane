/// Platform settings model (PRD Section 6.10, FR-102).
library;

class PlatformSettingsModel {
  final String platformName;
  final String contactEmail;
  final String contactPhone;
  final int orderPaymentTimeoutMinutes; // e.g. 120 (2 hours)
  final String termsOfServiceUrl;
  final String privacyPolicyUrl;
  final String refundPolicySummary;
  final DateTime lastUpdatedAt;
  final String lastUpdatedBy;

  const PlatformSettingsModel({
    required this.platformName,
    required this.contactEmail,
    required this.contactPhone,
    required this.orderPaymentTimeoutMinutes,
    required this.termsOfServiceUrl,
    required this.privacyPolicyUrl,
    required this.refundPolicySummary,
    required this.lastUpdatedAt,
    required this.lastUpdatedBy,
  });

  factory PlatformSettingsModel.fromJson(Map<String, dynamic> json) {
    return PlatformSettingsModel(
      platformName: json['platformName']?.toString() ?? json['platform_name']?.toString() ?? 'E-Ticket Event Platform',
      contactEmail: json['contactEmail']?.toString() ?? json['contact_email']?.toString() ?? '',
      contactPhone: json['contactPhone']?.toString() ?? json['contact_phone']?.toString() ?? '',
      orderPaymentTimeoutMinutes: (json['orderPaymentTimeoutMinutes'] ?? json['order_payment_timeout_minutes'] ?? 120) as int,
      termsOfServiceUrl: json['termsOfServiceUrl']?.toString() ?? json['terms_of_service_url']?.toString() ?? '',
      privacyPolicyUrl: json['privacyPolicyUrl']?.toString() ?? json['privacy_policy_url']?.toString() ?? '',
      refundPolicySummary: json['refundPolicySummary']?.toString() ?? json['refund_policy_summary']?.toString() ?? '',
      lastUpdatedAt: DateTime.tryParse(json['lastUpdatedAt']?.toString() ?? json['updated_at']?.toString() ?? '') ?? DateTime.now(),
      lastUpdatedBy: json['lastUpdatedBy']?.toString() ?? json['updated_by']?.toString() ?? 'Super Admin',
    );
  }

  PlatformSettingsModel copyWith({
    String? platformName,
    String? contactEmail,
    String? contactPhone,
    int? orderPaymentTimeoutMinutes,
    String? termsOfServiceUrl,
    String? privacyPolicyUrl,
    String? refundPolicySummary,
    DateTime? lastUpdatedAt,
    String? lastUpdatedBy,
  }) {
    return PlatformSettingsModel(
      platformName: platformName ?? this.platformName,
      contactEmail: contactEmail ?? this.contactEmail,
      contactPhone: contactPhone ?? this.contactPhone,
      orderPaymentTimeoutMinutes:
          orderPaymentTimeoutMinutes ?? this.orderPaymentTimeoutMinutes,
      termsOfServiceUrl: termsOfServiceUrl ?? this.termsOfServiceUrl,
      privacyPolicyUrl: privacyPolicyUrl ?? this.privacyPolicyUrl,
      refundPolicySummary: refundPolicySummary ?? this.refundPolicySummary,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      lastUpdatedBy: lastUpdatedBy ?? this.lastUpdatedBy,
    );
  }
}

