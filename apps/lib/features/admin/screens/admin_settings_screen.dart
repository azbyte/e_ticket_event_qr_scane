/// Admin platform settings management screen (PRD Section 6.10, FR-102, FR-103).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/admin/admin_settings_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_settings_service.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final AdminSettingsService _settingsService = AdminSettingsService.instance;
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _commCtrl;
  late TextEditingController _fixedFeeCtrl;
  late TextEditingController _timeoutCtrl;
  late TextEditingController _refundCtrl;

  PlatformSettingsModel? _currentSettings;
  List<FeeChangeHistoryEntry> _feeHistory = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _commCtrl.dispose();
    _fixedFeeCtrl.dispose();
    _timeoutCtrl.dispose();
    _refundCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final settings = await _settingsService.getSettings();
      final history = await _settingsService.getFeeHistory();

      _nameCtrl = TextEditingController(text: settings.platformName);
      _emailCtrl = TextEditingController(text: settings.contactEmail);
      _phoneCtrl = TextEditingController(text: settings.contactPhone);
      _commCtrl = TextEditingController(
        text: settings.ticketCommissionRate.toString(),
      );
      _fixedFeeCtrl = TextEditingController(
        text: settings.fixedServiceFee.toInt().toString(),
      );
      _timeoutCtrl = TextEditingController(
        text: settings.orderPaymentTimeoutMinutes.toString(),
      );
      _refundCtrl = TextEditingController(text: settings.refundPolicySummary);

      if (!mounted) return;
      setState(() {
        _currentSettings = settings;
        _feeHistory = history;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error is FormatException
            ? error.message
            : 'Gagal memuat pengaturan dari database.';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate() || _currentSettings == null) return;

    final newComm =
        double.tryParse(_commCtrl.text.trim()) ??
        _currentSettings!.ticketCommissionRate;
    final newFixed =
        double.tryParse(_fixedFeeCtrl.text.trim()) ??
        _currentSettings!.fixedServiceFee;

    final isFeeChanged =
        newComm != _currentSettings!.ticketCommissionRate ||
        newFixed != _currentSettings!.fixedServiceFee;

    if (isFeeChanged) {
      // Prompt for mandatory reason when fee changes (FR-103)
      final reasonCtrl = TextEditingController();
      final shouldProceed = await showAppDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Konfirmasi Perubahan Tarif Komisi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Perubahan komisi dari ${_currentSettings!.ticketCommissionRate}% menjadi $newComm% akan dicatat ke dalam riwayat pengaturan dan Audit Log (FR-103). Perubahan tidak berlaku surut untuk transaksi lama.',
                style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                decoration: const InputDecoration(
                  labelText: 'Alasan Perubahan Biaya/Komisi *',
                  hintText: 'Misal: Penyesuaian kebijakan kuartal baru',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (reasonCtrl.text.trim().isNotEmpty) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Simpan & Catat Log'),
            ),
          ],
        ),
      );

      if (shouldProceed != true) return;
      await _executeSave(reasonCtrl.text.trim());
    } else {
      await _executeSave(null);
    }
  }

  Future<void> _executeSave(String? feeChangeReason) async {
    setState(() => _isSaving = true);
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final updated = _currentSettings!.copyWith(
      platformName: _nameCtrl.text.trim(),
      contactEmail: _emailCtrl.text.trim(),
      contactPhone: _phoneCtrl.text.trim(),
      ticketCommissionRate:
          double.tryParse(_commCtrl.text.trim()) ??
          _currentSettings!.ticketCommissionRate,
      fixedServiceFee:
          double.tryParse(_fixedFeeCtrl.text.trim()) ??
          _currentSettings!.fixedServiceFee,
      orderPaymentTimeoutMinutes:
          int.tryParse(_timeoutCtrl.text.trim()) ??
          _currentSettings!.orderPaymentTimeoutMinutes,
      refundPolicySummary: _refundCtrl.text.trim(),
    );

    try {
      await _settingsService.updateSettings(
        updated,
        actorId: auth.user?.id ?? '',
        actorName: auth.user?.name ?? 'Admin Platform',
        reason: feeChangeReason,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is FormatException ? error.message : 'Gagal menyimpan pengaturan ke database. Periksa koneksi backend.',
          ),
        ),
      );
      return;
    }

    if (mounted) {
      setState(() => _isSaving = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('Pengaturan platform berhasil disimpan.')),
      );
      _loadSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_isLoading) {
      body = const AdminLoadingView(message: 'Memuat pengaturan platform...');
    } else if (_loadError != null) {
      body = AdminErrorView(
        title: 'Gagal memuat pengaturan',
        message:
            '$_loadError!\nPastikan backend berjalan dan terhubung ke '
            'database.',
        onRetry: _loadSettings,
      );
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AdminSurface.gutterFor(constraints.maxWidth);
          return AdminContentFrame(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                gutter,
                gutter == 16 ? 8 : 16,
                gutter,
                32,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // General Identity
                    _buildSectionHeader(
                      'Identitas & Kontak Platform',
                      Icons.badge_outlined,
                    ),
                    AdminCard(
                      child: Column(
                        children: <Widget>[
                          TextFormField(
                            controller: _nameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nama Platform *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _emailCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Email Kontak Resmi *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nomor Bantuan / WhatsApp *',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Monetization & Fees (FR-102, FR-103)
                    _buildSectionHeader(
                      'Konfigurasi Tarif Komisi & Biaya (FR-103)',
                      Icons.monetization_on_outlined,
                    ),
                    AdminCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          AdminInfoBanner(
                            tone: AdminTone.brand,
                            icon: Icons.info_outline,
                            message:
                                'Sesuai keputusan produk C-01: Komisi platform '
                                '(5%) dan biaya layanan tetap (Rp 5.000) '
                                'bersifat tetap (read-only).',
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: TextFormField(
                                  controller: _commCtrl,
                                  readOnly: true,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Komisi Tiket (%) [Read-Only]',
                                    suffixText: '%',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                    filled: true,
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                      ? 'Wajib diisi'
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _fixedFeeCtrl,
                                  readOnly: true,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'Biaya Layanan Tetap [Read-Only]',
                                    prefixText: 'Rp ',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                    filled: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _timeoutCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Batas Waktu Pembayaran Order (Menit)',
                              suffixText: 'menit',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Policy Summary
                    _buildSectionHeader(
                      'Kebijakan Pengembalian Dana (Refund)',
                      Icons.policy_outlined,
                    ),
                    AdminCard(
                      child: TextFormField(
                        controller: _refundCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Ringkasan Kebijakan Refund',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Submit Button
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.save),
                      label: Text(
                        _isSaving ? 'Menyimpan...' : 'Simpan Pengaturan',
                      ),
                      onPressed: _isSaving ? null : _handleSave,
                    ),
                    const SizedBox(height: 28),

                    // Fee Adjustment History Section (FR-103)
                    _buildSectionHeader(
                      'Riwayat Penyesuaian Tarif Komisi (FR-103)',
                      Icons.history,
                    ),
                    if (_feeHistory.isEmpty)
                      const Text(
                        'Belum ada riwayat perubahan tarif.',
                        style: TextStyle(color: AppTheme.slateGray),
                      )
                    else
                      ..._feeHistory.map(
                        (h) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AdminCard(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              leading: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: AppTheme.softTerracottaBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.trending_up,
                                  color: AppTheme.primaryColor,
                                  size: 18,
                                ),
                              ),
                              title: Text(
                                'Komisi: ${h.oldCommissionRate}% -> '
                                '${h.newCommissionRate}%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: AppTheme.fontSizeLabel,
                                  color: AppTheme.offBlack,
                                ),
                              ),
                              subtitle: Text(
                                '${h.reason}\nOleh: ${h.actorName} • '
                                '${h.timestamp.day}/${h.timestamp.month}/'
                                '${h.timestamp.year}',
                                style: const TextStyle(
                                  fontSize: AppTheme.fontSizeCaption,
                                  color: AppTheme.slateGray,
                                ),
                              ),
                              trailing: h.newFixedFee > 0
                                  ? Text(
                                      'Rp ${h.newFixedFee.toInt()}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.offBlack,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    return AdminShell(child: body);
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AdminSectionHeader(
        title: title,
        trailing: Icon(icon, size: 18, color: AppTheme.primaryColor),
      ),
    );
  }
}
