/// Package management screen for Platform Admin (PRD Section 6.5, FR-74, FR-75, FR-76).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/admin/admin_package_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_package_service.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';
import 'package_form_screen.dart';

class PackageManagementScreen extends StatefulWidget {
  const PackageManagementScreen({super.key});

  @override
  State<PackageManagementScreen> createState() =>
      _PackageManagementScreenState();
}

class _PackageManagementScreenState extends State<PackageManagementScreen> {
  final AdminPackageService _packageService = AdminPackageService.instance;
  List<AdminPackageModel> _packages = [];
  bool _isLoading = true;
  String _statusFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _loadPackages();
  }

  Future<void> _loadPackages() async {
    setState(() => _isLoading = true);
    try {
      final list = await _packageService.getPackages(
        statusFilter: _statusFilter == 'ALL' ? null : _statusFilter,
      );
      if (mounted) {
        setState(() {
          _packages = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatCurrency(double amount) {
    final whole = amount.truncate().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]}.',
    );
    final cents = (amount - amount.truncate()).abs().toStringAsFixed(2).substring(2);
    return 'Rp $whole${cents == '00' ? '' : ',$cents'}';
  }

  /// Membuka halaman form pembuatan paket (halaman penuh, bukan dialog).
  Future<void> _openCreatePackage() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const PackageFormScreen()),
    );
    if (created == true && mounted) {
      await _loadPackages();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Paket layanan baru berhasil dibuat.'),
        ),
      );
    }
  }

  /// Membuka halaman form perubahan paket (halaman penuh, bukan dialog).
  Future<void> _openEditPackage(AdminPackageModel pkg) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PackageFormScreen(initial: pkg),
      ),
    );
    if (updated == true && mounted) {
      await _loadPackages();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Paket "${pkg.name}" berhasil diperbarui.'),
        ),
      );
    }
  }

  void _showArchiveConfirmDialog(AdminPackageModel pkg) {
    final reasonCtrl = TextEditingController();
    showAppDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Arsipkan Paket Layanan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Apakah Anda yakin ingin mengarsipkan paket "${pkg.name}"? Paket yang diarsipkan tidak akan tampil bagi pendaftar baru tetapi data historis tetap aman.',
              style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Alasan Pengarsipan *',
                hintText: 'Misal: Penyesuaian skema harga baru',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.brown),
            onPressed: () async {
              final reason = reasonCtrl.text.trim();
              if (reason.isEmpty) return;
              final messenger = ScaffoldMessenger.of(context);
              final auth = context.read<AuthProvider>();
              Navigator.pop(ctx);

              await _packageService.archivePackage(
                pkg.id,
                actorId: auth.user?.id ?? 'usr-admin-01',
                actorName: auth.user?.name ?? 'Super Admin',
                reason: reason,
              );
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Paket "${pkg.name}" telah diarsipkan.'),
                ),
              );
              _loadPackages();
            },
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: Column(
            children: <Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  gutter == 16 ? 8 : 16,
                  gutter,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AdminPageHeader(
                      title: 'Manajemen Paket Layanan',
                      subtitle:
                          'Atur paket langganan Organizer: harga, batas '
                          'penggunaan, dan fitur tiap paket.',
                      trailing: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: _openCreatePackage,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Buat Paket'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AdminFilterChipBar(
                      children: <Widget>[
                        _buildFilterChip('Semua Paket', 'ALL'),
                        _buildFilterChip('Aktif', 'active'),
                        _buildFilterChip('Nonaktif', 'inactive'),
                        _buildFilterChip('Diarsipkan', 'archived'),
                      ],
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _isLoading
                    ? const AdminLoadingView(message: 'Memuat paket layanan...')
                    : _packages.isEmpty
                    ? const AdminEmptyView(
                        icon: Icons.inventory_2_outlined,
                        title: 'Tidak ada paket layanan ditemukan',
                        message:
                            'Belum ada paket pada filter ini. Buat paket baru '
                            'atau ubah filter status.',
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 16),
                        itemCount: _packages.length,
                        itemBuilder: (context, index) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildPackageCard(_packages[index]),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );

    return AdminShell(child: content);
  }

  /// Satu kartu paket layanan pada permukaan kartu standar.
  Widget _buildPackageCard(AdminPackageModel pkg) {
    return AdminCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          pkg.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppTheme.fontSizeBodyLarge,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            color: AppTheme.offBlack,
                          ),
                        ),
                        _buildStatusBadge(pkg.status),
                        AdminStatusChip(
                          label: pkg.billingModeLabel,
                          tone: pkg.isEventQuotaBased
                              ? AdminTone.brand
                              : AdminTone.neutral,
                          dense: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pkg.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeLabel,
                        height: 1.35,
                        color: AppTheme.slateGray,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                onSelected: (val) async {
                  if (val == 'edit') {
                    await _openEditPackage(pkg);
                  } else if (val == 'toggle') {
                    final messenger = ScaffoldMessenger.of(context);
                    final auth = context.read<AuthProvider>();
                    await _packageService.togglePackageStatus(
                      pkg.id,
                      actorId: auth.user?.id ?? 'usr-admin-01',
                      actorName: auth.user?.name ?? 'Super Admin',
                    );
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Status paket "${pkg.name}" berhasil diubah.',
                        ),
                      ),
                    );
                    _loadPackages();
                  } else if (val == 'archive') {
                    _showArchiveConfirmDialog(pkg);
                  }
                },
                itemBuilder: (context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Edit Paket'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'toggle',
                    child: Row(
                      children: <Widget>[
                        Icon(
                          pkg.isActive
                              ? Icons.pause_circle_outline
                              : Icons.play_circle_outline,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(pkg.isActive ? 'Nonaktifkan' : 'Aktifkan'),
                      ],
                    ),
                  ),
                  if (!pkg.isArchived)
                    PopupMenuItem(
                      value: 'archive',
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.archive_outlined,
                            size: 18,
                            color: AppTheme.warningColor,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Arsipkan',
                            style: TextStyle(color: AppTheme.warningColor),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Harga paket
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    pkg.isFree
                        ? 'Gratis'
                        : _formatCurrency(pkg.price),
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeBodyLarge,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  Text(
                    pkg.limitLabel,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeLabel,
                      color: AppTheme.slateGray,
                    ),
                  ),
                ],
              ),
              AdminStatusChip(
                label: '${pkg.activeSubscribersCount} Organizer Aktif',
                tone: AdminTone.brand,
              ),
            ],
          ),
          const Divider(height: 20),
          // Batas penggunaan & fitur paket
          Wrap(
            spacing: 16,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _buildFeatureChip(
                Icons.confirmation_number,
                'Maks ${pkg.maxTicketsPerEvent} Tiket/Event',
              ),
              _buildFeatureChip(
                Icons.badge,
                'Maks ${pkg.maxStaffPerEvent} Staf',
              ),
              if (pkg.hasAdvancedReports)
                _buildFeatureChip(Icons.analytics, 'Laporan Lanjutan'),
              if (pkg.hasExportAttendees)
                _buildFeatureChip(Icons.file_download, 'Ekspor Peserta'),
              if (pkg.hasCustomBranding)
                _buildFeatureChip(Icons.brush, 'Branding'),
              if (pkg.hasAnalytics)
                _buildFeatureChip(Icons.insights, 'Analitik'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    return AdminFilterChip(
      label: label,
      selected: _statusFilter == value,
      onSelected: (val) {
        if (val) {
          setState(() => _statusFilter = value);
          _loadPackages();
        }
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    final String label;
    final AdminTone tone;
    if (status == 'inactive') {
      label = 'NONAKTIF';
      tone = AdminTone.neutral;
    } else if (status == 'archived') {
      label = 'DIARSIPKAN';
      tone = AdminTone.warning;
    } else {
      label = 'AKTIF';
      tone = AdminTone.success;
    }
    return AdminStatusChip(label: label, tone: tone, dense: true);
  }

  Widget _buildFeatureChip(IconData icon, String text) {
    return SizedBox(
      width: 200,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 14, color: AppTheme.primaryColor),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.offBlack,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
