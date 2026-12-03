import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as core;
import '../../../core/widgets/responsive_layout.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../models/event/attendee_field_definition.dart';
import '../../../models/event/event_model.dart';
import '../../../models/event/ticket_type_model.dart';
import '../../../providers/order_provider.dart';
import '../../../services/public_event/public_event_service.dart';
import '../../organizer/events/widgets/organizer_summary_widgets.dart';
import 'public_registration_confirm_screen.dart';

/// Registrasi guest satu tiket tanpa akun (PRD §7, AC-04; D1-4).
///
/// Formulir ini **tidak** langsung membuat pesanan: setelah data tervalidasi,
/// peserta diarahkan ke halaman konfirmasi nama + email agar e-ticket tidak
/// terkirim ke alamat yang salah.
class PublicRegistrationScreen extends StatefulWidget {
  const PublicRegistrationScreen({
    super.key,
    required this.eventId,
    this.service,
    this.orderProvider,
  });

  final String eventId;

  /// Dapat diganti pada test untuk state loading/error tanpa HTTP.
  final PublicEventService? service;

  /// Dapat diganti pada test; default memakai provider aplikasi.
  final OrderProvider? orderProvider;

  @override
  State<PublicRegistrationScreen> createState() =>
      _PublicRegistrationScreenState();
}

enum _RegistrationStatus { loading, ready, unavailable, error }

class _PublicRegistrationScreenState extends State<PublicRegistrationScreen> {
  late final PublicEventService _service =
      widget.service ?? PublicEventService();
  late final OrderProvider _orderProvider =
      widget.orderProvider ?? OrderProvider.instance;

  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};
  final Map<String, bool> _checkboxValues = <String, bool>{};
  final Map<String, String> _selectValues = <String, String>{};

  /// Kunci idempotensi pesanan. Dibuat ulang bila isian berubah agar server
  /// tidak mengembalikan pesanan lama (mis. setelah email diperbaiki).
  String _idempotencyKey = _newIdempotencyKey();
  String? _lastSubmittedSignature;

  _RegistrationStatus _status = _RegistrationStatus.loading;
  PublicEventData? _data;
  String? _message;
  String? _selectedTicketTypeId;
  bool _isSubmitting = false;

  static String _newIdempotencyKey() {
    final random = Random.secure();
    return List<int>.generate(
      32,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _status = _RegistrationStatus.loading;
      _message = null;
    });
    try {
      final data = await _service.loadEvent(widget.eventId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _status = _RegistrationStatus.ready;
        _prepareFieldState(data.event);
      });
    } on PublicEventUnavailableException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.message;
        _status = _RegistrationStatus.unavailable;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.toString();
        _status = _RegistrationStatus.error;
      });
    }
  }

  void _prepareFieldState(EventModel event) {
    for (final field in event.resolvedAttendeeFields) {
      if (field.isCheckbox) {
        _checkboxValues.putIfAbsent(field.key, () => false);
      } else if (field.isSelect) {
        _selectValues.putIfAbsent(field.key, () => '');
      } else {
        _controllers.putIfAbsent(field.key, TextEditingController.new);
      }
    }
  }

  String _priceLabel(double value) =>
      value <= 0 ? 'Gratis' : OrganizerFormatters.rupiah(value);

  TicketTypeModel? get _selectedTicketType {
    final data = _data;
    if (data == null || _selectedTicketTypeId == null) return null;
    for (final type in data.ticketTypes) {
      if (type.id == _selectedTicketTypeId) return type;
    }
    return null;
  }

  String? _validateField(AttendeeFieldDefinition field, String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) {
      return field.required ? '"${field.label}" wajib diisi.' : null;
    }
    if (field.isEmail &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)) {
      return 'Format email tidak valid.';
    }
    if (field.isNumber && num.tryParse(value) == null) {
      return '"${field.label}" harus berupa angka.';
    }
    if (field.isDate && DateTime.tryParse(value) == null) {
      return '"${field.label}" harus berupa tanggal (YYYY-MM-DD).';
    }
    return null;
  }

  Map<String, dynamic> _collectAnswers(EventModel event) {
    final answers = <String, dynamic>{};
    for (final field in event.resolvedAttendeeFields) {
      if (field.isCheckbox) {
        answers[field.key] = _checkboxValues[field.key] ?? false;
      } else if (field.isSelect) {
        final value = _selectValues[field.key] ?? '';
        if (value.isNotEmpty) answers[field.key] = value;
      } else {
        final value = _controllers[field.key]?.text.trim() ?? '';
        if (value.isNotEmpty) answers[field.key] = value;
      }
    }
    return answers;
  }

  Future<void> _submit() async {
    final data = _data;
    final ticketType = _selectedTicketType;
    if (data == null || ticketType == null) {
      _showMessage('Pilih satu kategori tiket terlebih dahulu.');
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      _showMessage('Periksa kembali data peserta.');
      return;
    }

    final event = data.event;
    final answers = _collectAnswers(event);
    final name = (answers['name'] ?? '').toString().trim();
    final email = (answers['email'] ?? '').toString().trim();
    final phone = (answers['phone'] ?? '').toString().trim();
    final customFields = <String, dynamic>{
      for (final entry in answers.entries)
        if (entry.key != 'name' && entry.key != 'email' && entry.key != 'phone')
          entry.key: entry.value,
    };

    PublicRegistrationDraft buildDraft(String key) => PublicRegistrationDraft(
      event: event,
      ticketType: ticketType,
      name: name,
      email: email,
      phone: phone,
      customFields: customFields,
      idempotencyKey: key,
    );

    var draft = buildDraft(_idempotencyKey);
    // Isian berubah sejak percobaan sebelumnya (mis. email diperbaiki): pakai
    // kunci baru supaya server tidak mengembalikan pesanan dengan data lama.
    if (_lastSubmittedSignature != null &&
        _lastSubmittedSignature != draft.signature) {
      _idempotencyKey = _newIdempotencyKey();
      draft = buildDraft(_idempotencyKey);
    }
    _lastSubmittedSignature = draft.signature;

    setState(() => _isSubmitting = true);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PublicRegistrationConfirmScreen(
          draft: draft,
          orderProvider: _orderProvider,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pendaftaran Peserta')),
      body: SafeArea(child: _buildBody()),
      bottomNavigationBar: _status == _RegistrationStatus.ready
          ? _buildSubmitBar()
          : null,
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case _RegistrationStatus.loading:
        return const _PublicRegistrationSkeleton(
          key: Key('public-registration-loading'),
        );
      case _RegistrationStatus.unavailable:
        return _buildMessageState(
          key: const Key('public-registration-unavailable'),
          icon: Icons.event_busy_outlined,
          title: 'Pendaftaran tidak tersedia',
          message: _message ?? 'Event belum dipublikasikan.',
        );
      case _RegistrationStatus.error:
        return _buildMessageState(
          key: const Key('public-registration-error'),
          icon: Icons.cloud_off_outlined,
          title: 'Gagal memuat formulir',
          message: _message ?? 'Periksa koneksi lalu coba lagi.',
          color: AppTheme.errorColor,
        );
      case _RegistrationStatus.ready:
        return _buildForm(_data!);
    }
  }

  Widget _buildMessageState({
    required Key key,
    required IconData icon,
    required String title,
    required String message,
    Color? color,
  }) => Center(
    key: key,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 64, color: color ?? AppTheme.textMuted),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeCardHeading,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.neutralStrong),
          ),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: _load, child: const Text('Coba Lagi')),
        ],
      ),
    ),
  );

  Widget _buildForm(PublicEventData data) {
    final event = data.event;
    final now = DateTime.now();
    final selected = _selectedTicketType;

    final keyboard = ResponsiveLayout.keyboardInset(context);

    return ResponsivePage(
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: ResponsiveLayout.pagePadding(context, bottom: 24 + keyboard),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _eventHeader(event),
              const SizedBox(height: 20),
              _sectionTitle('1. Pilih kategori tiket'),
              const SizedBox(height: 6),
              Text(
                'Satu pendaftaran hanya untuk satu tiket dan satu peserta.',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.slateGray,
                ),
              ),
              const SizedBox(height: 12),
              if (data.ticketTypes.isEmpty)
                Container(
                  key: const Key('public-registration-empty-tickets'),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.neutralSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Belum ada kategori tiket yang dapat dipesan.',
                    style: TextStyle(color: AppTheme.neutral),
                  ),
                )
              else
                ...data.ticketTypes.map((type) => _ticketOption(type, now)),
              const SizedBox(height: 20),
              _sectionTitle('2. Data peserta'),
              const SizedBox(height: 6),
              Text(
                'Tidak perlu akun. E-ticket dikirim ke email yang diisi.',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.slateGray,
                ),
              ),
              const SizedBox(height: 14),
              ...event.resolvedAttendeeFields.map(_buildField),
              const SizedBox(height: 20),
              _sectionTitle('3. Ringkasan biaya'),
              const SizedBox(height: 10),
              Builder(
                builder: (context) {
                  final ticketPrice = selected?.price ?? 0.0;
                  final hasSelection = selected != null;
                  final serviceFee = hasSelection
                      ? AppConstants.serviceFeeForSubtotal(ticketPrice)
                      : 0.0;
                  final grandTotal = hasSelection
                      ? AppConstants.grandTotalForSubtotal(ticketPrice)
                      : 0.0;
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.neutralSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.warmLightGray),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            // Nama kategori dibiarkan menyusut agar harga tidak
                            // terdorong keluar layar pada ponsel sempit.
                            Expanded(
                              child: Text(
                                selected?.name ?? 'Belum memilih tiket',
                                style: TextStyle(color: AppTheme.neutralStrong),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              hasSelection ? _priceLabel(ticketPrice) : 'Rp 0',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                'Biaya admin (10%)',
                                style: TextStyle(color: AppTheme.neutralStrong),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              !hasSelection
                                  ? 'Rp 0'
                                  : serviceFee > 0
                                  ? OrganizerFormatters.rupiah(serviceFee)
                                  : 'Gratis',
                              key: const Key('public-registration-service-fee'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),
                        Row(
                          children: <Widget>[
                            const Expanded(
                              child: Text(
                                'Total pembayaran',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              hasSelection ? _priceLabel(grandTotal) : 'Rp 0',
                              key: const Key('public-registration-grand-total'),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          !hasSelection
                              ? 'Pilih kategori tiket untuk melihat biaya admin 10% dan total.'
                              : ticketPrice > 0
                              ? 'Termasuk biaya admin 10% (${OrganizerFormatters.rupiah(serviceFee)}) untuk Virtual Account.'
                              : 'Tiket gratis tidak dikenakan biaya admin.',
                          style: TextStyle(
                            fontSize: AppTheme.fontSizeCaption,
                            color: AppTheme.slateGray,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bilah aksi lengket di bagian bawah agar tombol konfirmasi tetap mudah
  /// dijangkau pada perangkat berlayar sempit/pendek (termasuk 320×640).
  Widget _buildSubmitBar() {
    final selected = _selectedTicketType;
    final compact = ResponsiveLayout.isCompact(context);
    final horizontal = compact ? 16.0 : 24.0;
    final label = selected != null && selected.price <= 0
        ? 'Daftar Sekarang (Gratis)'
        : 'Lanjut ke Konfirmasi Data';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        border: Border(top: BorderSide(color: AppTheme.subtleGray)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.shadowBase.withValues(alpha: 0.08),
            offset: const Offset(0, -4),
            blurRadius: 16,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: compact
                  ? ResponsiveLayout.maxContentWidth
                  : ResponsiveLayout.actionMaxWidth,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontal,
                vertical: 12,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  key: const Key('public-registration-submit'),
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  // Tidak ada indikator berputar di sini: tombol hanya membuka
                  // halaman konfirmasi (tanpa menunggu jaringan), sedangkan
                  // proses pesanan berjalan di halaman konfirmasi.
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: AppTheme.fontSizeButton,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _eventHeader(EventModel event) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppTheme.primaryColor.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
    ),
    child: Row(
      children: <Widget>[
        Icon(Icons.event, color: AppTheme.primaryColor, size: 34),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                event.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizeBodyLarge,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                core.DateUtils.formatDateTime(event.startDateTime),
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.neutralStrong,
                ),
              ),
              Text(
                event.location ?? event.onlineUrl ?? 'Online',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.neutralStrong,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _sectionTitle(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: AppTheme.fontSizeBodyLarge,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _ticketOption(TicketTypeModel type, DateTime now) {
    final available = type.isSellableAt(now);
    final selected = _selectedTicketTypeId == type.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: Key('public-registration-ticket-${type.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: available
            ? () => setState(() => _selectedTicketTypeId = type.id)
            : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: available ? AppTheme.pureWhite : AppTheme.neutralSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.primaryColor : AppTheme.warmLightGray,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: available ? AppTheme.primaryColor : AppTheme.textMuted,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      type.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTheme.fontSizeBodyLarge,
                        color: available ? AppTheme.offBlack : AppTheme.neutral,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      available
                          ? 'Sisa kuota: ${type.remainingQuota}'
                          : 'Tidak tersedia',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: available ? AppTheme.slateGray : Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _priceLabel(type.price),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: available ? AppTheme.primaryColor : AppTheme.neutral,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(AttendeeFieldDefinition field) {
    if (field.isCheckbox) {
      return CheckboxListTile(
        key: Key('public-registration-field-${field.key}'),
        contentPadding: EdgeInsets.zero,
        value: _checkboxValues[field.key] ?? false,
        onChanged: (checked) =>
            setState(() => _checkboxValues[field.key] = checked ?? false),
        title: Text(field.required ? '${field.label} *' : field.label),
        controlAffinity: ListTileControlAffinity.leading,
      );
    }
    if (field.isSelect) {
      final current = _selectValues[field.key];
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          key: Key('public-registration-field-${field.key}'),
          initialValue: field.options.contains(current) ? current : null,
          decoration: InputDecoration(
            labelText: field.required ? '${field.label} *' : field.label,
          ),
          items: field.options
              .map(
                (option) => DropdownMenuItem<String>(
                  value: option,
                  child: Text(option),
                ),
              )
              .toList(growable: false),
          onChanged: (value) =>
              setState(() => _selectValues[field.key] = value ?? ''),
          validator: (value) =>
              field.required && (value == null || value.trim().isEmpty)
              ? '"${field.label}" wajib dipilih.'
              : null,
        ),
      );
    }

    final controller = _controllers.putIfAbsent(
      field.key,
      TextEditingController.new,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: Key('public-registration-field-${field.key}'),
        controller: controller,
        maxLines: field.isMultiline ? 3 : 1,
        keyboardType: field.isNumber
            ? TextInputType.number
            : field.isEmail
            ? TextInputType.emailAddress
            : field.isPhone
            ? TextInputType.phone
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: field.required ? '${field.label} *' : field.label,
          hintText: field.isDate ? 'YYYY-MM-DD' : null,
        ),
        validator: (value) => _validateField(field, value),
      ),
    );
  }
}

/// Kerangka formulir pendaftaran publik.
///
/// Menampilkan ringkasan event, pilihan tipe tiket, dan isian peserta dalam
/// bentuk blok — bukan spinner — sehingga formulir asli mengisi ruang yang
/// sudah disediakan tanpa lompatan tata letak.
class _PublicRegistrationSkeleton extends StatelessWidget {
  const _PublicRegistrationSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat formulir pendaftaran',
      child: ResponsivePage(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: ResponsiveLayout.pagePadding(context, bottom: 28),
          children: <Widget>[
            const SkeletonLine(height: 22, widthFactor: 0.7),
            const SizedBox(height: 10),
            const SkeletonLine(height: 14, widthFactor: 0.45),
            const SizedBox(height: 22),
            const SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SkeletonLine(width: 120, height: 14),
                  SizedBox(height: 16),
                  SkeletonField(labelWidth: 84),
                  SizedBox(height: 16),
                  SkeletonField(labelWidth: 72),
                  SizedBox(height: 16),
                  SkeletonField(labelWidth: 96),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SkeletonLine(width: 104, height: 14),
                  SizedBox(height: 16),
                  SkeletonListTile(showTrailing: false, padding: EdgeInsets.zero),
                  SizedBox(height: 8),
                  SkeletonListTile(showTrailing: false, padding: EdgeInsets.zero),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const SkeletonBox(height: 48, width: double.infinity, radius: 12),
          ],
        ),
      ),
    );
  }
}

