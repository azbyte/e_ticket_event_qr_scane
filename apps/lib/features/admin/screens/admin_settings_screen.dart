/// Admin platform settings management screen (PRD Section 6.10, FR-102).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/admin/admin_settings_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_settings_service.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key, this.service});

  final AdminSettingsService? service;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  late final AdminSettingsService _settingsService;
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _timeoutCtrl = TextEditingController();
  final TextEditingController _refundCtrl = TextEditingController();

  PlatformSettingsModel? _currentSettings;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _settingsService = widget.service ?? AdminSettingsService.instance;
    _loadSettings();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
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

      _nameCtrl.text = settings.platformName;
      _emailCtrl.text = settings.contactEmail;
      _phoneCtrl.text = settings.contactPhone;
      _timeoutCtrl.text = settings.orderPaymentTimeoutMinutes.toString();
      _refundCtrl.text = settings.refundPolicySummary;

      if (!mounted) return;
      setState(() {
        _currentSettings = settings;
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
    await _executeSave();
  }

  Future<void> _executeSave() async {
    setState(() => _isSaving = true);
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final updated = _currentSettings!.copyWith(
      platformName: _nameCtrl.text.trim(),
      contactEmail: _emailCtrl.text.trim(),
      contactPhone: _phoneCtrl.text.trim(),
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
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is FormatException
                ? error.message
                : 'Gagal menyimpan pengaturan ke database. Periksa koneksi backend.',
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

                    // Order & System Admin Fee Policy
                    _buildSectionHeader(
                      'Konfigurasi Order & Biaya Sistem',
                      Icons.receipt_long_outlined,
                    ),
                    AdminCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const AdminInfoBanner(
                            tone: AdminTone.brand,
                            icon: Icons.info_outline,
                            message:
                                'Biaya admin order ditentukan otomatis oleh '
                                'sistem sebesar 10% dari subtotal tiket '
                                '(tiket gratis Rp 0).',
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
                            validator: (v) {
                              final parsed = int.tryParse((v ?? '').trim());
                              if (parsed == null || parsed <= 0) {
                                return 'Masukkan angka menit lebih dari 0';
                              }
                              return null;
                            },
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
