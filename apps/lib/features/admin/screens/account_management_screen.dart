/// Account management screen (admin) — PRD sections 6.4, 7.6, FR-87, FR-88.
///
/// Management of Platform Users (Organizers & Participants), status suspension
/// with mandatory reason recording, and simulated audit logging.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/app_environment.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_audit_log_service.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../../../models/admin/admin_account_model.dart';
import '../../../services/mock/admin_demo_fixtures.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

export '../../../models/admin/admin_account_model.dart'
    show PlatformAccountItem;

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
  String _statusFilter = 'all'; // all, active, disabled
  List<PlatformAccountItem> _accounts = [];
  bool _isLoading = false;

  // Data demo hanya dikompilasi saat mode demo/test/non-release.
  static List<PlatformAccountItem> _seedAccountsIfAllowed() =>
      AppEnvironment.compileDemoFixtures
          ? AdminDemoFixtures.seedAccounts()
          : const <PlatformAccountItem>[];

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (AppConfig.mockMode || AppEnvironment.isTestEnvironment) {
      _accounts = List<PlatformAccountItem>.from(_seedAccountsIfAllowed());
    } else {
      _accounts = [];
    }
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
    if (AppConfig.mockMode || AppEnvironment.isTestEnvironment) {
      if (mounted) {
        setState(() {
          _accounts = List<PlatformAccountItem>.from(_seedAccountsIfAllowed());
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
                  style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Sesuai ketentuan PRD FR-88, penangguhan akun WAJIB mencatat alasan pada AuditLog:',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    fontWeight: FontWeight.w600,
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

    if (!AppConfig.mockMode && !AppEnvironment.isTestEnvironment) {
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
            backgroundColor: AppTheme.softRedBg,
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
        backgroundColor: AppTheme.softRedBg,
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
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: Colors.red.shade900,
                    ),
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

              if (!AppConfig.mockMode && !AppEnvironment.isTestEnvironment) {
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
                      backgroundColor: AppTheme.softRedBg,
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
                  gutter == 16 ? 0 : 8,
                  gutter,
                  8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, inner) {
                        final stacked = inner.maxWidth < 520;
                        final search = AdminSearchField(
                          controller: _searchController,
                          hintText: 'Cari nama, email, organisasi...',
                          onChanged: (_) => setState(() {}),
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
                              filter,
                            ],
                          );
                        }
                        return Row(
                          children: <Widget>[
                            Expanded(child: search),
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
    return AdminShell(title: 'Pengelolaan Akun Platform', child: content);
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
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: AppTheme.fontSizeBody,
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
                          style: TextStyle(
                            fontSize: AppTheme.fontSizeCaption,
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
                  'Penyelenggara: ${item.organizationName ?? "-"} • Paket: '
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
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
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
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: AppTheme.ashGray,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isSelf)
                    Text(
                      'Akun Anda Saat Ini',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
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
                        side: BorderSide(color: AppTheme.errorColor),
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
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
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
