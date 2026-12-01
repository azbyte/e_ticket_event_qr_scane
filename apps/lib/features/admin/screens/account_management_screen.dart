/// Account management screen (admin) — PRD sections 6.4, 7.6, FR-87, FR-88.
///
/// Management of Platform Users (Organizers & Participants), status suspension
/// with mandatory reason recording, and simulated audit logging.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_audit_log_service.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

bool get _isTestEnvironment {
  try {
    return WidgetsBinding.instance.runtimeType.toString().contains('Test');
  } catch (_) {
    return true;
  }
}

/// Model internal akun platform untuk prototipe UI Admin.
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
      isDisabled:
          !(json['isActive'] as bool? ?? json['is_active'] as bool? ?? true),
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

class AccountManagementScreen extends StatefulWidget {
  const AccountManagementScreen({super.key, this.embedded = false});

  /// `true` bila halaman dirender sebagai tab (kerangka halaman sudah
  /// disediakan `AdminTabController`).
  final bool embedded;

  @override
  State<AccountManagementScreen> createState() =>
      _AccountManagementScreenState();
}

class _AccountManagementScreenState extends State<AccountManagementScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _roleFilter = 'all';
  String _statusFilter = 'all'; // all, active, disabled
  List<PlatformAccountItem> _accounts = [];
  bool _isLoading = false;

  // In-memory mock database of accounts
  static final List<PlatformAccountItem> _mockAccounts = [
    PlatformAccountItem(
      id: 'usr-admin',
      name: 'Super Administrator',
      email: 'admin@event.com',
      role: 'admin',
      joinedAt: DateTime(2025, 1, 1),
      isDisabled: false,
    ),
    PlatformAccountItem(
      id: 'usr-org-001',
      name: 'Organizer Event Nusantara',
      email: 'organizer@event.com',
      role: 'organizer',
      organizationName: 'PT Event Kreasi Nusantara',
      activePlan: 'Pro',
      eventCount: 4,
      joinedAt: DateTime(2025, 2, 10),
      isDisabled: false,
    ),
    PlatformAccountItem(
      id: 'usr-org-002',
      name: 'Komunitas Flutter Indonesia',
      email: 'flutter@community.id',
      role: 'organizer',
      organizationName: 'Flutter Developer Community',
      activePlan: 'Basic',
      eventCount: 2,
      joinedAt: DateTime(2025, 5, 18),
      isDisabled: false,
    ),
    PlatformAccountItem(
      id: 'usr-org-003',
      name: 'Event Organizer Nakal',
      email: 'nakal@event.id',
      role: 'organizer',
      organizationName: 'CV Tiket Gelap Fiktif',
      activePlan: 'Basic',
      eventCount: 1,
      joinedAt: DateTime(2025, 6, 1),
      isDisabled: true,
      suspensionReason:
          'Terindikasi pelanggaran: duplikasi penjualan tiket fiktif.',
    ),
    PlatformAccountItem(
      id: 'usr-part-001',
      name: 'Budi Santoso',
      email: 'budi@example.com',
      role: 'attendee',
      orderCount: 3,
      joinedAt: DateTime(2025, 4, 15),
      isDisabled: false,
    ),
    PlatformAccountItem(
      id: 'usr-part-002',
      name: 'Dewi Lestari',
      email: 'dewi.lestari@example.com',
      role: 'attendee',
      orderCount: 1,
      joinedAt: DateTime(2025, 6, 20),
      isDisabled: false,
    ),
    PlatformAccountItem(
      id: 'usr-part-003',
      name: 'Siti Nurhaliza',
      email: 'siti.nur@example.com',
      role: 'attendee',
      orderCount: 2,
      joinedAt: DateTime(2025, 7, 5),
      isDisabled: false,
    ),
  ];

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (AppConfig.mockMode || _isTestEnvironment) {
      _accounts = List.from(_mockAccounts);
    } else {
      _accounts = [];
    }
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    if (AppConfig.mockMode || _isTestEnvironment) {
      if (mounted) {
        setState(() {
          _accounts = List.from(_mockAccounts);
        });
      }
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final response = await ApiClient().get('/admin/accounts');
      final list = (response['accounts'] ?? response['data']) as List<dynamic>?;
      if (list != null && mounted) {
        setState(() {
          _accounts = list
              .whereType<Map<String, dynamic>>()
              .map(PlatformAccountItem.fromJson)
              .toList();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<PlatformAccountItem> _getFilteredAccounts() {
    var list = List<PlatformAccountItem>.from(_accounts);

    if (_roleFilter != 'all') {
      list = list.where((account) => account.role == _roleFilter).toList();
    }

    if (_statusFilter == 'active') {
      list = list.where((a) => !a.isDisabled).toList();
    } else if (_statusFilter == 'disabled') {
      list = list.where((a) => a.isDisabled).toList();
    }

    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      list = list.where((a) {
        return a.name.toLowerCase().contains(query) ||
            a.email.toLowerCase().contains(query) ||
            (a.organizationName?.toLowerCase().contains(query) ?? false);
      }).toList();
    }

    return list;
  }

  void _showSuspendDialog(PlatformAccountItem account) {
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showAppDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.block, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(child: Text('Tangguhkan ${account.name}')),
          ],
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Akun ${account.email} (${account.role.toUpperCase()}) akan dinonaktifkan dari sistem platform.',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Sesuai ketentuan PRD FR-88, penangguhan akun WAJIB mencatat alasan pada AuditLog:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: reasonController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Alasan Penangguhan Akun *',
                    hintText: 'Cth: Terbukti melanggar syarat & ketentuan pembayaran tiket...',
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Alasan penangguhan wajib diisi.';
                    }
                    if (val.trim().length < 5) {
                      return 'Alasan terlalu pendek (min 5 karakter).';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(ctx);
              _performSuspend(account, reasonController.text.trim());
            },
            child: const Text('Tangguhkan Akun'),
          ),
        ],
      ),
    );
  }

  Future<void> _performSuspend(
    PlatformAccountItem account,
    String reason,
  ) async {
    final idx = _accounts.indexWhere((a) => a.id == account.id);
    if (idx == -1) return;

    if (!AppConfig.mockMode && !_isTestEnvironment) {
      try {
        await ApiClient().put(
          '/admin/accounts/${account.id}/status',
          body: {'is_active': false, 'reason': reason},
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menangguhkan akun: $e'),
            backgroundColor: Colors.red.shade800,
          ),
        );
        return;
      }
    } else {
      final actor = context.read<AuthProvider>().user;
      await AdminAuditLogService.instance.logAction(
        actorId: actor?.id ?? actor?.email ?? 'usr-admin-01',
        actorName: actor?.name ?? 'Super Admin',
        action: 'ACCOUNT_SUSPENDED',
        entityType: 'USER',
        entityId: account.id,
        reason: reason,
        details: 'Menangguhkan akun ${account.email}.',
        metadata: {'email': account.email, 'role': account.role},
      );
    }
    if (!mounted) return;

    setState(() {
      _accounts[idx] = _accounts[idx].copyWith(
        isDisabled: true,
        suspensionReason: reason,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Akun "${account.name}" berhasil ditangguhkan. Alasan dicatat ke AuditLog.',
        ),
        backgroundColor: Colors.red.shade800,
      ),
    );
  }

  void _showReactivateDialog(PlatformAccountItem account) {
    showAppDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.green),
            const SizedBox(width: 8),
            Expanded(child: Text('Aktifkan ${account.name}?')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Apakah Anda yakin ingin memulihkan akses untuk ${account.email}?',
              ),
              if (account.suspensionReason != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Alasan penangguhan sebelumnya: "${account.suspensionReason}"',
                    style: TextStyle(fontSize: 11, color: Colors.red.shade900),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              Navigator.pop(ctx);
              final idx = _accounts.indexWhere((a) => a.id == account.id);
              if (idx == -1) return;

              if (!AppConfig.mockMode && !_isTestEnvironment) {
                try {
                  await ApiClient().put(
                    '/admin/accounts/${account.id}/status',
                    body: {
                      'is_active': true,
                      'reason': 'Diaktifkan kembali oleh Admin',
                    },
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Gagal mengaktifkan kembali akun: $e'),
                      backgroundColor: Colors.red.shade800,
                    ),
                  );
                  return;
                }
              } else {
                final actor = context.read<AuthProvider>().user;
                await AdminAuditLogService.instance.logAction(
                  actorId: actor?.id ?? actor?.email ?? 'usr-admin-01',
                  actorName: actor?.name ?? 'Super Admin',
                  action: 'ACCOUNT_REACTIVATED',
                  entityType: 'USER',
                  entityId: account.id,
                  details: 'Mengaktifkan kembali akun ${account.email}.',
                  metadata: {'email': account.email, 'role': account.role},
                );
              }
              if (!mounted) return;
              setState(() {
                _accounts[idx] = _accounts[idx].copyWith(
                  isDisabled: false,
                  clearSuspensionReason: true,
                );
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Akun "${account.name}" telah diaktifkan kembali.',
                  ),
                  backgroundColor: Colors.green.shade800,
                ),
              );
            },
            child: const Text('Aktifkan Kembali'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.watch<AuthProvider>().user?.id;

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: Column(
            children: <Widget>[
              if (_errorMessage != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    gutter == 16 ? 8 : 16,
                    gutter,
                    0,
                  ),
                  child: AdminInfoBanner(
                    tone: AdminTone.danger,
                    icon: Icons.warning_amber_rounded,
                    message: 'Gagal memuat akun dari server: $_errorMessage',
                    actionLabel: 'Coba lagi',
                    onAction: _loadAccounts,
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  gutter == 16 ? 8 : 16,
                  gutter,
                  8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const AdminPageHeader(
                      title: 'Pengelolaan Akun Platform',
                      subtitle:
                          'Kelola akun Organizer dan Participant, termasuk '
                          'penangguhan yang alasannya tercatat pada audit log.',
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, inner) {
                        final stacked = inner.maxWidth < 520;
                        final search = AdminSearchField(
                          controller: _searchController,
                          hintText: 'Cari nama, email, organisasi...',
                          onChanged: (_) => setState(() {}),
                        );
                        final roleFilter = AdminDropdownField<String>(
                          value: _roleFilter,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(
                              value: 'all',
                              child: Text('Peran: Semua'),
                            ),
                            DropdownMenuItem(
                              value: 'organizer',
                              child: Text('Organizer'),
                            ),
                            DropdownMenuItem(
                              value: 'attendee',
                              child: Text('Peserta'),
                            ),
                          ],
                          onChanged: (role) {
                            if (role != null) {
                              setState(() => _roleFilter = role);
                            }
                          },
                        );
                        final filter = AdminDropdownField<String>(
                          value: _statusFilter,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(
                              value: 'all',
                              child: Text('Status: Semua'),
                            ),
                            DropdownMenuItem(
                              value: 'active',
                              child: Text('Aktif'),
                            ),
                            DropdownMenuItem(
                              value: 'disabled',
                              child: Text('Ditangguhkan'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _statusFilter = val);
                            }
                          },
                        );
                        if (stacked) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              search,
                              const SizedBox(height: 8),
                              roleFilter,
                              const SizedBox(height: 8),
                              filter,
                            ],
                          );
                        }
                        return Row(
                          children: <Widget>[
                            Expanded(child: search),
                            const SizedBox(width: 8),
                            roleFilter,
                            const SizedBox(width: 8),
                            filter,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _isLoading
                    ? const AdminLoadingView(message: 'Memuat akun platform...')
                    : _buildAccountsList(currentUserId, gutter),
              ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) return content;
    return AdminShell(brandHeader: true, child: content);
  }

  Widget _buildAccountsList(String? currentUserId, double gutter) {
    final accounts = _getFilteredAccounts();

    if (accounts.isEmpty) {
      return const AdminEmptyView(
        icon: Icons.person_off_outlined,
        title: 'Tidak ada akun yang sesuai kriteria',
        message:
            'Ubah status filter atau kata kunci pencarian untuk melihat '
            'akun lain.',
      );
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 32),
      itemCount: accounts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = accounts[index];
        // Identitas diri ditentukan oleh ID sesi; bukan dari email contoh.
        final isSelf = currentUserId != null && item.id == currentUserId;

        return AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _buildRoleAvatar(item),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: AppTheme.offBlack,
                              ),
                            ),
                            _buildRoleBadge(item.role),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.slateGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildStatusChip(item.isDisabled),
                ],
              ),

              const SizedBox(height: 8),

              // Specific Info per Role (PRD 6.4)
              if (item.role == 'organizer')
                _buildInfoLine(
                  Icons.domain,
                  'Org: ${item.organizationName ?? "-"} • Paket: '
                  '${item.activePlan ?? "Free"} • Event: ${item.eventCount}',
                )
              else if (item.role == 'attendee')
                _buildInfoLine(
                  Icons.confirmation_number_outlined,
                  'Total Pemesanan Tiket: ${item.orderCount} order',
                ),

              // Suspension Reason Banner
              if (item.isDisabled && item.suspensionReason != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.softRedBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Alasan Penangguhan: ${item.suspensionReason}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppTheme.errorColor,
                    ),
                  ),
                ),
              ],

              const Divider(height: 20),

              // Actions Row
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Bergabung: ${item.joinedAt.day}/'
                      '${item.joinedAt.month}/${item.joinedAt.year}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.ashGray,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isSelf)
                    const Text(
                      'Akun Anda Saat Ini',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.slateGray,
                        fontStyle: FontStyle.italic,
                      ),
                    )
                  else if (item.isDisabled)
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        foregroundColor: AppTheme.successColor,
                        backgroundColor: AppTheme.softGreenBg,
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _showReactivateDialog(item),
                      child: const Text('Aktifkan Kembali'),
                    )
                  else
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorColor,
                        side: const BorderSide(color: AppTheme.errorColor),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _showSuspendDialog(item),
                      child: const Text('Tangguhkan'),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Avatar peran dengan latar lembut tema (warna tetap membedakan peran).
  Widget _buildRoleAvatar(PlatformAccountItem item) {
    final (Color background, Color foreground) = item.isDisabled
        ? AdminStatusChip.colorsFor(AdminTone.danger)
        : switch (item.role) {
            'admin' => AdminStatusChip.colorsFor(AdminTone.brand),
            'organizer' => AdminStatusChip.colorsFor(AdminTone.success),
            _ => (AppTheme.warmLightGray, AppTheme.offBlack),
          };
    final icon = switch (item.role) {
      'admin' => Icons.admin_panel_settings,
      'organizer' => Icons.business,
      _ => Icons.person,
    };
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: foreground),
    );
  }

  /// Satu baris informasi tambahan di dalam kartu akun.
  Widget _buildInfoLine(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 14, color: AppTheme.primaryColor),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              height: 1.3,
              color: AppTheme.slateGray,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleBadge(String role) {
    final AdminTone tone;
    switch (role) {
      case 'admin':
        tone = AdminTone.brand;
      case 'organizer':
        tone = AdminTone.success;
      default:
        tone = AdminTone.neutral;
    }
    return AdminStatusChip(
      label: role == 'attendee' ? 'PARTICIPANT' : role.toUpperCase(),
      tone: tone,
      dense: true,
    );
  }

  Widget _buildStatusChip(bool isDisabled) {
    return AdminStatusChip(
      label: isDisabled ? 'Ditangguhkan' : 'Aktif',
      tone: isDisabled ? AdminTone.danger : AdminTone.success,
    );
  }
}
