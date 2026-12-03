/// Form tambah/ubah paket layanan Admin (PRD Section 6.5, FR-74, FR-75, FR-76).
///
/// Halaman penuh — bukan dialog — mengikuti pola form kategori tiket pada
/// Organizer (`OrganizerTicketTypeFormScreen`): pengguna berpindah ke layar
/// tersendiri, mengisi form, lalu kembali ke daftar paket setelah simpan atau
/// batal. Latar memakai `AdminPageBackground` yang sama dengan halaman Admin
/// lain sehingga perpindahan tidak terasa melompat antar tema.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/admin/admin_package_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_package_service.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_page_background.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class PackageFormScreen extends StatefulWidget {
  const PackageFormScreen({super.key, this.initial});

  /// Null berarti membuat paket baru.
  final AdminPackageModel? initial;

  @override
  State<PackageFormScreen> createState() => _PackageFormScreenState();
}

class _PackageFormScreenState extends State<PackageFormScreen> {
  final AdminPackageService _packageService = AdminPackageService.instance;
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _price;
  late final TextEditingController _durationValue;
  late final TextEditingController _maxActiveEvents;
  late final TextEditingController _maxTicketsPerEvent;
  late final TextEditingController _maxStaffPerEvent;

  late bool _isFree;
  late String _durationUnit;
  late bool _hasAdvancedReports;
  late bool _hasExportAttendees;
  late bool _hasCustomBranding;
  late bool _hasAnalytics;

  bool _saving = false;
  bool _saved = false;
  String? _errorMessage;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.initial;
    _name = TextEditingController(text: existing?.name ?? '');
    _description = TextEditingController(text: existing?.description ?? '');
    _price = TextEditingController(
      text: existing != null ? existing.price.toStringAsFixed(0) : '0',
    );
    _durationValue = TextEditingController(
      text: existing?.durationValue.toString() ?? '1',
    );
    _durationUnit = existing?.durationUnit ?? 'month';
    _maxActiveEvents = TextEditingController(
      text: existing != null ? existing.maxActiveEvents.toString() : '5',
    );
    _maxTicketsPerEvent = TextEditingController(
      text: existing != null ? existing.maxTicketsPerEvent.toString() : '500',
    );
    _maxStaffPerEvent = TextEditingController(
      text: existing != null ? existing.maxStaffPerEvent.toString() : '5',
    );
    _isFree = existing?.isFree ?? false;
    _hasAdvancedReports = existing?.hasAdvancedReports ?? false;
    _hasExportAttendees = existing?.hasExportAttendees ?? false;
    _hasCustomBranding = existing?.hasCustomBranding ?? false;
    _hasAnalytics = existing?.hasAnalytics ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _durationValue.dispose();
    _maxActiveEvents.dispose();
    _maxTicketsPerEvent.dispose();
    _maxStaffPerEvent.dispose();
    super.dispose();
  }

  String? _requiredValidator(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Wajib diisi' : null;

  String? _requiredNumberValidator(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Wajib diisi';
    final parsed = int.tryParse(text);
    if (parsed == null) return 'Harus berupa angka';
    if (parsed <= 0) return 'Harus lebih dari 0';
    return null;
  }

  String? _priceValidator(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Wajib diisi';
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite) return 'Harus berupa angka';
    if (parsed < 0 || (!_isFree && parsed == 0)) {
      return _isFree ? 'Harga tidak boleh negatif' : 'Harga harus lebih dari 0';
    }
    return null;
  }

  /// Ada isian yang berbeda dari data awal? Dipakai untuk menahan pengguna
  /// dengan konfirmasi saat keluar agar isian tidak hilang tanpa sengaja.
  bool get _isDirty {
    final existing = widget.initial;
    if (existing == null) {
      return _name.text.trim().isNotEmpty ||
          _description.text.trim().isNotEmpty ||
          _price.text.trim() != '0' ||
          _durationValue.text.trim() != '1' ||
          _durationUnit != 'month' ||
          _maxActiveEvents.text.trim() != '5' ||
          _maxTicketsPerEvent.text.trim() != '500' ||
          _maxStaffPerEvent.text.trim() != '5' ||
          _isFree ||
          _hasAdvancedReports ||
          _hasExportAttendees ||
          _hasCustomBranding ||
          _hasAnalytics;
    }
    return _name.text.trim() != existing.name ||
        _description.text.trim() != existing.description ||
        (double.tryParse(_price.text.trim()) ?? 0) != existing.price ||
        (int.tryParse(_durationValue.text.trim()) ?? 0) !=
            existing.durationValue ||
        _durationUnit != existing.durationUnit ||
        (int.tryParse(_maxActiveEvents.text.trim()) ?? 0) !=
            existing.maxActiveEvents ||
        (int.tryParse(_maxTicketsPerEvent.text.trim()) ?? 0) !=
            existing.maxTicketsPerEvent ||
        (int.tryParse(_maxStaffPerEvent.text.trim()) ?? 0) !=
            existing.maxStaffPerEvent ||
        _isFree != existing.isFree ||
        _hasAdvancedReports != existing.hasAdvancedReports ||
        _hasExportAttendees != existing.hasExportAttendees ||
        _hasCustomBranding != existing.hasCustomBranding ||
        _hasAnalytics != existing.hasAnalytics;
  }

  Future<void> _handleBack() async {
    if (_saving) return;
    if (!_isDirty) {
      Navigator.of(context).pop(_saved);
      return;
    }
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tinggalkan formulir?'),
        content: const Text(
          'Perubahan yang belum disimpan akan hilang jika Anda keluar dari '
          'halaman ini.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tetap di sini'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (shouldLeave == true && mounted) {
      Navigator.of(context).pop(false);
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    final existing = widget.initial;
    final pkg = AdminPackageModel(
      id: existing?.id ?? 'pkg-${DateTime.now().millisecondsSinceEpoch}',
      name: _name.text.trim(),
      description: _description.text.trim(),
      price: _isFree ? 0 : (double.tryParse(_price.text.trim()) ?? 0),
      durationValue: int.tryParse(_durationValue.text.trim()) ?? 1,
      durationUnit: _durationUnit,
      status: existing?.status ?? 'active',
      isFree: _isFree,
      maxActiveEvents: int.tryParse(_maxActiveEvents.text.trim()) ?? 2,
      maxTicketsPerEvent: int.tryParse(_maxTicketsPerEvent.text.trim()) ?? 100,
      maxStaffPerEvent: int.tryParse(_maxStaffPerEvent.text.trim()) ?? 2,
      hasAdvancedReports: _hasAdvancedReports,
      hasExportAttendees: _hasExportAttendees,
      hasCustomBranding: _hasCustomBranding,
      hasAnalytics: _hasAnalytics,
      activeSubscribersCount: existing?.activeSubscribersCount ?? 0,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    final auth = context.read<AuthProvider>();
    final actorId = auth.user?.id ?? 'usr-admin-01';
    final actorName = auth.user?.name ?? 'Super Admin';

    try {
      if (existing == null) {
        await _packageService.createPackage(
          pkg,
          actorId: actorId,
          actorName: actorName,
        );
      } else {
        await _packageService.updatePackage(
          pkg,
          actorId: actorId,
          actorName: actorName,
          reason: 'Pembaruan data paket oleh admin.',
        );
      }
      if (!mounted) return;
      _saved = true;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorMessage =
            'Paket gagal disimpan. Periksa kembali data lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const Positioned.fill(child: AdminPageBackground()),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Text(
              _isEditing ? 'Ubah Paket Layanan' : 'Buat Paket Layanan',
            ),
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            shape: const Border(),
            leading: IconButton(
              tooltip: 'Kembali',
              icon: const Icon(Icons.arrow_back),
              onPressed: _saving ? null : _handleBack,
            ),
            actions: <Widget>[
              TextButton(
                onPressed: _saving ? null : _handleBack,
                child: const Text('Batal'),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final gutter = AdminSurface.gutterFor(constraints.maxWidth);
              return AdminContentFrame(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 32),
                    children: <Widget>[
                      AdminPageHeader(
                        title: _isEditing
                            ? 'Ubah Paket Layanan'
                            : 'Buat Paket Layanan Baru',
                        subtitle:
                            'Lengkapi nama, harga, batas penggunaan, dan fitur '
                            'paket. Paket aktif langsung tampil pada katalog '
                            'langganan Organizer.',
                      ),
                      if (_errorMessage != null) ...<Widget>[
                        const SizedBox(height: 12),
                        AdminInfoBanner(
                          message: _errorMessage!,
                          tone: AdminTone.danger,
                          icon: Icons.error_outline,
                        ),
                      ],
                      const SizedBox(height: 16),
                      _buildBasicSection(),
                      const SizedBox(height: 16),
                      _buildPricingSection(),
                      const SizedBox(height: 16),
                      _buildLimitsSection(),
                      const SizedBox(height: 16),
                      _buildFeaturesSection(),
                      const SizedBox(height: 24),
                      _buildActions(),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSection({required String title, required List<Widget> children}) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AdminSectionHeader(title: title),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildBasicSection() {
    return _buildSection(
      title: 'Informasi Dasar',
      children: <Widget>[
        TextFormField(
          controller: _name,
          enabled: !_saving,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Nama Paket *',
            hintText: 'Contoh: Professional Plus',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          validator: _requiredValidator,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _description,
          enabled: !_saving,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Deskripsi Paket *',
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
            isDense: true,
          ),
          validator: _requiredValidator,
        ),
      ],
    );
  }

  Widget _buildPricingSection() {
    return _buildSection(
      title: 'Harga',
      children: <Widget>[
        SwitchListTile(
          title: const Text('Paket Gratis (Free)'),
          subtitle: const Text('Aktifkan jika paket tidak berbayar.'),
          value: _isFree,
          onChanged: _saving
              ? null
              : (val) => setState(() {
                  _isFree = val;
                  if (_isFree) {
                    _price.text = '0';
                    _maxTicketsPerEvent.text = '100';
                  }
                }),
          contentPadding: EdgeInsets.zero,
        ),
        if (!_isFree) ...<Widget>[
          const SizedBox(height: 4),
          TextFormField(
            controller: _price,
            enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Harga paket (Rp) *',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            validator: _priceValidator,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _durationValue,
            enabled: !_saving,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Lama berlangganan *',
              hintText: 'Contoh: 3',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            validator: _requiredNumberValidator,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _durationUnit,
            style: Theme.of(context).textTheme.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Satuan durasi *',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem(value: 'day', child: Text('Hari')),
              DropdownMenuItem(value: 'week', child: Text('Minggu')),
              DropdownMenuItem(value: 'month', child: Text('Bulan')),
              DropdownMenuItem(value: 'year', child: Text('Tahun')),
            ],
            onChanged: _saving
                ? null
                : (value) {
                    if (value != null) setState(() => _durationUnit = value);
                  },
          ),
        ],
      ],
    );
  }

  Widget _buildLimitsSection() {
    return _buildSection(
      title: 'Batasan Penggunaan',
      children: <Widget>[
        TextFormField(
          controller: _maxActiveEvents,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Maks Event Aktif *',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          validator: (value) {
            final error = _requiredNumberValidator(value);
            if (error != null) return error;
            if (_isFree && int.parse(value!.trim()) > 100) {
              return 'Paket gratis maksimal 100 tiket';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _maxTicketsPerEvent,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Maks Tiket / Event *',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          validator: _requiredNumberValidator,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _maxStaffPerEvent,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Maks Staf / Event *',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          validator: _requiredNumberValidator,
        ),
      ],
    );
  }

  Widget _buildFeaturesSection() {
    return _buildSection(
      title: 'Fitur Paket',
      children: <Widget>[
        CheckboxListTile(
          title: const Text('Laporan Lanjutan'),
          value: _hasAdvancedReports,
          onChanged: _saving
              ? null
              : (v) => setState(() => _hasAdvancedReports = v ?? false),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        CheckboxListTile(
          title: const Text('Ekspor Data Peserta'),
          value: _hasExportAttendees,
          onChanged: _saving
              ? null
              : (v) => setState(() => _hasExportAttendees = v ?? false),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        CheckboxListTile(
          title: const Text('Kustomisasi Branding & Sertifikat'),
          value: _hasCustomBranding,
          onChanged: _saving
              ? null
              : (v) => setState(() => _hasCustomBranding = v ?? false),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        CheckboxListTile(
          title: const Text('Analitik & Grafik Komprehensif'),
          value: _hasAnalytics,
          onChanged: _saving
              ? null
              : (v) => setState(() => _hasAnalytics = v ?? false),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ],
    );
  }

  Widget _buildActions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        TextButton(
          onPressed: _saving ? null : _handleBack,
          child: const Text('Batal'),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: _saving ? null : _submit,
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_outlined, size: 18),
          label: Text(
            _saving
                ? 'Menyimpan...'
                : (_isEditing ? 'Perbarui Paket' : 'Simpan Paket'),
          ),
        ),
      ],
    );
  }
}

/// Pembungkus rute `/admin/packages/:id/edit`.
///
/// Router hanya membawa `id`; data paket diambil lebih dulu lewat service
/// sebelum form ditampilkan. Dengan cara ini URL halaman tetap dapat dibuka
/// langsung (deep link / refresh browser) tanpa bergantung pada state daftar.
class PackageEditScreen extends StatefulWidget {
  const PackageEditScreen({super.key, required this.packageId});

  final String packageId;

  @override
  State<PackageEditScreen> createState() => _PackageEditScreenState();
}

class _PackageEditScreenState extends State<PackageEditScreen> {
  final AdminPackageService _packageService = AdminPackageService.instance;

  Future<AdminPackageModel?>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<AdminPackageModel?> _load() async {
    final list = await _packageService.getPackages();
    for (final pkg in list) {
      if (pkg.id == widget.packageId) return pkg;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminPackageModel?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Stack(
            children: <Widget>[
              const Positioned.fill(child: AdminPageBackground()),
              Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                  title: const Text('Ubah Paket Layanan'),
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  shape: const Border(),
                ),
                body: const AdminLoadingView(
                  message: 'Memuat data paket layanan...',
                ),
              ),
            ],
          );
        }

        final pkg = snapshot.data;
        if (pkg == null) {
          return Stack(
            children: <Widget>[
              const Positioned.fill(child: AdminPageBackground()),
              Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                  title: const Text('Ubah Paket Layanan'),
                  backgroundColor: Colors.transparent,
                  surfaceTintColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  shape: const Border(),
                ),
                body: AdminEmptyView(
                  icon: Icons.inventory_2_outlined,
                  title: 'Paket tidak ditemukan',
                  message:
                      'Paket layanan tidak tersedia atau sudah dihapus. '
                      'Kembali ke daftar paket untuk memilih paket lain.',
                  actionLabel: 'Kembali',
                  onAction: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          );
        }

        return PackageFormScreen(initial: pkg);
      },
    );
  }
}

