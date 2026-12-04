/// Admin package entity model (PRD Section 6.5, FR-74, FR-75, FR-76).
///
/// Paket langganan memiliki dua mekanisme pembatasan:
/// - [billingModeDuration]: dibatasi masa aktif (`durationValue` +
///   `durationUnit`).
/// - [billingModeEventQuota]: dibatasi jumlah event yang dapat dibuat
///   (`eventsQuota`).
library;

class AdminPackageModel {
  static const String billingModeDuration = 'duration';
  static const String billingModeEventQuota = 'event_quota';

  final String id;
  final String name;
  final String description;
  final double price;
  final String billingMode;
  final int durationValue;
  final String durationUnit;
  final int? eventsQuota;
  final String status; // 'active', 'inactive', 'archived'
  final bool isFree;
  final int? maxActiveEvents;
  final int maxTicketsPerEvent;
  final int maxStaffPerEvent;
  final bool hasAdvancedReports;
  final bool hasExportAttendees;
  final bool hasCustomBranding;
  final bool hasAnalytics;
  final int activeSubscribersCount;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const AdminPackageModel({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    this.billingMode = billingModeDuration,
    this.durationValue = 1,
    this.durationUnit = 'month',
    this.eventsQuota,
    required this.status,
    required this.isFree,
    this.maxActiveEvents,
    required this.maxTicketsPerEvent,
    required this.maxStaffPerEvent,
    required this.hasAdvancedReports,
    required this.hasExportAttendees,
    required this.hasCustomBranding,
    required this.hasAnalytics,
    this.activeSubscribersCount = 0,
    required this.createdAt,
    this.updatedAt,
  });

  bool get isActive => status == 'active';
  bool get isInactive => status == 'inactive';
  bool get isArchived => status == 'archived';

  /// Paket dibatasi jumlah event (bukan masa aktif).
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

  /// Label mekanisme paket untuk badge di daftar/form Admin.
  String get billingModeLabel =>
      isEventQuotaBased ? 'BERBASIS KUOTA EVENT' : 'BERBASIS WAKTU';

  /// Ringkasan batas paket sesuai mekanismenya.
  String get limitLabel => isEventQuotaBased
      ? 'Kuota ${eventsQuota ?? 0} event'
      : 'Masa aktif: $durationLabel';

  AdminPackageModel copyWith({
    String? name,
    String? description,
    double? price,
    String? billingMode,
    int? durationValue,
    String? durationUnit,
    int? eventsQuota,
    String? status,
    bool? isFree,
    int? maxActiveEvents,
    int? maxTicketsPerEvent,
    int? maxStaffPerEvent,
    bool? hasAdvancedReports,
    bool? hasExportAttendees,
    bool? hasCustomBranding,
    bool? hasAnalytics,
    int? activeSubscribersCount,
    DateTime? updatedAt,
    bool clearMaxActiveEvents = false,
  }) {
    return AdminPackageModel(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      billingMode: billingMode ?? this.billingMode,
      durationValue: durationValue ?? this.durationValue,
      durationUnit: durationUnit ?? this.durationUnit,
      eventsQuota: eventsQuota ?? this.eventsQuota,
      status: status ?? this.status,
      isFree: isFree ?? this.isFree,
      maxActiveEvents:
          clearMaxActiveEvents ? null : (maxActiveEvents ?? this.maxActiveEvents),
      maxTicketsPerEvent: maxTicketsPerEvent ?? this.maxTicketsPerEvent,
      maxStaffPerEvent: maxStaffPerEvent ?? this.maxStaffPerEvent,
      hasAdvancedReports: hasAdvancedReports ?? this.hasAdvancedReports,
      hasExportAttendees: hasExportAttendees ?? this.hasExportAttendees,
      hasCustomBranding: hasCustomBranding ?? this.hasCustomBranding,
      hasAnalytics: hasAnalytics ?? this.hasAnalytics,
      activeSubscribersCount:
          activeSubscribersCount ?? this.activeSubscribersCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

