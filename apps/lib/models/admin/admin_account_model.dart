/// Model akun platform untuk manajemen pengguna di Portal Admin.
library;

class PlatformAccountItem {
  final String id;
  final String name;
  final String email;
  final String role; // 'admin' | 'organizer' | 'attendee'
  final String? organizationName;
  final String? activePlan;
  final int eventCount;
  final int orderCount;
  final DateTime joinedAt;
  final bool isDisabled;
  final String? suspensionReason;

  const PlatformAccountItem({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.organizationName,
    this.activePlan,
    this.eventCount = 0,
    this.orderCount = 0,
    required this.joinedAt,
    this.isDisabled = false,
    this.suspensionReason,
  });

  factory PlatformAccountItem.fromJson(Map<String, dynamic> json) {
    final hasIsActive =
        json.containsKey('isActive') || json.containsKey('is_active');
    final isDisabled = hasIsActive
        ? !(json['isActive'] as bool? ?? json['is_active'] as bool? ?? true)
        : (json['is_disabled'] == true || json['status'] == 'SUSPENDED');
    return PlatformAccountItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Pengguna',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString().toLowerCase() ?? 'attendee',
      organizationName:
          json['organizationName']?.toString() ??
          json['organization_name']?.toString(),
      activePlan:
          json['activePlan']?.toString() ?? json['active_plan']?.toString(),
      eventCount: (json['eventCount'] ?? json['event_count'] ?? 0) is int
          ? (json['eventCount'] ?? json['event_count'] ?? 0) as int
          : int.tryParse(
                  json['eventCount']?.toString() ??
                      json['event_count']?.toString() ??
                      '0',
                ) ??
                0,
      orderCount: (json['orderCount'] ?? json['order_count'] ?? 0) is int
          ? (json['orderCount'] ?? json['order_count'] ?? 0) as int
          : int.tryParse(
                  json['orderCount']?.toString() ??
                      json['order_count']?.toString() ??
                      '0',
                ) ??
                0,
      joinedAt:
          DateTime.tryParse(
            json['createdAt']?.toString() ??
                json['created_at']?.toString() ??
                '',
          ) ??
          DateTime.now(),
      isDisabled: isDisabled,
      suspensionReason:
          json['suspensionReason']?.toString() ??
          json['suspension_reason']?.toString(),
    );
  }

  PlatformAccountItem copyWith({
    String? id,
    String? name,
    String? email,
    String? role,
    String? organizationName,
    String? activePlan,
    int? eventCount,
    int? orderCount,
    DateTime? joinedAt,
    bool? isDisabled,
    String? suspensionReason,
    bool clearSuspensionReason = false,
  }) {
    return PlatformAccountItem(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      organizationName: organizationName ?? this.organizationName,
      activePlan: activePlan ?? this.activePlan,
      eventCount: eventCount ?? this.eventCount,
      orderCount: orderCount ?? this.orderCount,
      joinedAt: joinedAt ?? this.joinedAt,
      isDisabled: isDisabled ?? this.isDisabled,
      suspensionReason: clearSuspensionReason
          ? null
          : (suspensionReason ?? this.suspensionReason),
    );
  }
}
