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

  void _showPackageFormDialog([AdminPackageModel? existing]) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final priceMonthCtrl = TextEditingController(
      text: existing != null ? existing.priceMonthly.toInt().toString() : '0',
    );
    final priceYearCtrl = TextEditingController(
      text: existing != null ? existing.priceYearly.toInt().toString() : '0',
    );
    final maxEventsCtrl = TextEditingController(
      text: existing != null ? existing.maxActiveEvents.toString() : '5',
    );
    final maxTicketsCtrl = TextEditingController(
      text: existing != null ? existing.maxTicketsPerEvent.toString() : '500',
    );
    final maxStaffCtrl = TextEditingController(
      text: existing != null ? existing.maxStaffPerEvent.toString() : '5',
    );

    bool isFree = existing?.isFree ?? false;
    bool hasReports = existing?.hasAdvancedReports ?? false;
    bool hasExport = existing?.hasExportAttendees ?? false;
    bool hasBranding = existing?.hasCustomBranding ?? false;
    bool hasAnalytics = existing?.hasAnalytics ?? false;

    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Buat Paket Layanan Baru' : 'Edit Paket Layanan',
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Paket *',
                      hintText: 'Contoh: Professional Plus',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Nama wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi Paket *',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Deskripsi wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Paket Gratis (Free)'),
                    subtitle: const Text('Centang jika paket tidak berbayar.'),
                    value: isFree,
                    onChanged: (val) {
                      setDialogState(() {
                        isFree = val;
                        if (isFree) {
                          priceMonthCtrl.text = '0';
                          priceYearCtrl.text = '0';
                        }
                      });
                    },
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (!isFree) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: priceMonthCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Harga / Bulan (Rp) *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: priceYearCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Harga / Tahun (Rp) *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Text(
                    'Batasan Penggunaan:',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: AppTheme.fontSizeLabel,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: maxEventsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Maks Event Aktif',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: maxTicketsCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Maks Tiket/Event',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: maxStaffCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Maks Staf',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Fitur Tambahan:',
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: AppTheme.fontSizeLabel,
                    ),
                  ),
                  CheckboxListTile(
                    title: const Text('Laporan Penjualan Lanjutan'),
                    value: hasReports,
                    onChanged: (v) =>
                        setDialogState(() => hasReports = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    title: const Text('Ekspor Data Peserta (CSV/Excel)'),
                    value: hasExport,
                    onChanged: (v) =>
                        setDialogState(() => hasExport = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    title: const Text('Kustomisasi Branding & Sertifikat'),
                    value: hasBranding,
                    onChanged: (v) =>
                        setDialogState(() => hasBranding = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    title: const Text('Analitik & Grafik Komprehensif'),
                    value: hasAnalytics,
                    onChanged: (v) =>
                        setDialogState(() => hasAnalytics = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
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
              onPressed: () async {
                if (formKey.currentState!.validate()) {
                  final messenger = ScaffoldMessenger.of(context);
                  final auth = context.read<AuthProvider>();
                  final actorId = auth.user?.id ?? 'usr-admin-01';
                  final actorName = auth.user?.name ?? 'Super Admin';

                  final pkg = AdminPackageModel(
                    id:
                        existing?.id ??
                        'pkg-${DateTime.now().millisecondsSinceEpoch}',
                    name: nameCtrl.text.trim(),
                    description: descCtrl.text.trim(),
                    priceMonthly:
                        double.tryParse(priceMonthCtrl.text.trim()) ?? 0,
                    priceYearly:
                        double.tryParse(priceYearCtrl.text.trim()) ?? 0,
                    status: existing?.status ?? 'active',
                    isFree: isFree,
                    maxActiveEvents:
                        int.tryParse(maxEventsCtrl.text.trim()) ?? 2,
                    maxTicketsPerEvent:
                        int.tryParse(maxTicketsCtrl.text.trim()) ?? 100,
                    maxStaffPerEvent:
                        int.tryParse(maxStaffCtrl.text.trim()) ?? 2,
                    hasAdvancedReports: hasReports,
                    hasExportAttendees: hasExport,
                    hasCustomBranding: hasBranding,
                    hasAnalytics: hasAnalytics,
                    activeSubscribersCount:
                        existing?.activeSubscribersCount ?? 0,
                    createdAt: existing?.createdAt ?? DateTime.now(),
                  );

                  Navigator.pop(ctx);
                  if (existing == null) {
                    await _packageService.createPackage(
                      pkg,
                      actorId: actorId,
                      actorName: actorName,
                    );
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('Paket "${pkg.name}" berhasil dibuat.'),
                      ),
                    );
                  } else {
                    await _packageService.updatePackage(
                      pkg,
                      actorId: actorId,
                      actorName: actorName,
                      reason: 'Pembaruan data paket oleh admin.',
                    );
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Paket "${pkg.name}" berhasil diperbarui.',
                        ),
                      ),
                    );
                  }
                  _loadPackages();
                }
              },
              child: Text(existing == null ? 'Simpan Paket' : 'Perbarui'),
            ),
          ],
        ),
      ),
    );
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
                        onPressed: () => _showPackageFormDialog(),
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
                        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 32),
                        itemCount: _packages.length,
                        itemBuilder: (context, index) =>
                            _buildPackageCard(_packages[index]),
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
                          style: const TextStyle(
                            fontSize: AppTheme.fontSizeBodyLarge,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            color: AppTheme.offBlack,
                          ),
                        ),
                        _buildStatusBadge(pkg.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pkg.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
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
                    _showPackageFormDialog(pkg);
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
                    const PopupMenuItem(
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
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    pkg.isFree
                        ? 'Gratis'
                        : 'Rp ${pkg.priceMonthly.toInt()} / bulan',
                    style: const TextStyle(
                      fontSize: AppTheme.fontSizeBodyLarge,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  if (!pkg.isFree)
                    Text(
                      '(Rp ${pkg.priceYearly.toInt()} / thn)',
                      style: const TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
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
            spacing: 12,
            runSpacing: 6,
            children: <Widget>[
              _buildFeatureChip(
                Icons.event,
                'Maks ${pkg.maxActiveEvents} Event',
              ),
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 14, color: AppTheme.primaryColor),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.offBlack,
            ),
          ),
        ),
      ],
    );
  }
}
