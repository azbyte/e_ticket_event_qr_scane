/// Halaman autentikasi staf dari tautan akses staf.
///
/// Dua bentuk tautan didukung:
///  - `{origin}/staff-access/event/{eventId}` — **mekanisme aktif**. Satu tautan
///    dipakai seluruh staf event; setiap staf memasukkan kode akses unik miliknya.
///  - `{origin}/staff-access/{invitationId}` — tautan lama per undangan, tetap
///    dibuka agar tautan yang sudah dibagikan tidak langsung mati.
///
/// Halaman ini SELALU meminta kode akses; pengunjung tidak pernah diarahkan
/// langsung ke scanner. Kode divalidasi backend (`POST /api/staff-access/validate`)
/// yang mencari undangan berdasarkan event pada tautan + hash kode, lalu memeriksa
/// status undangan dan masa berlaku. Bila kode salah/tidak aktif, halaman
/// menampilkan penolakan dan tidak membuka scanner.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../routes/app_routes.dart';
import '../../../services/staff_access/staff_access_service.dart';

class StaffAccessScreen extends StatefulWidget {
  const StaffAccessScreen({
    super.key,
    this.invitationId,
    this.eventId,
    this.service,
  }) : assert(
         invitationId != null || eventId != null,
         'StaffAccessScreen membutuhkan invitationId atau eventId',
       );

  /// Id undangan dari tautan lama (`/staff-access/{invitationId}`).
  final String? invitationId;

  /// Id event dari tautan SATU event (`/staff-access/event/{eventId}`).
  final String? eventId;

  /// Dapat diganti pada test agar tidak memanggil HTTP.
  final StaffAccessService? service;

  @override
  State<StaffAccessScreen> createState() => _StaffAccessScreenState();
}

class _StaffAccessScreenState extends State<StaffAccessScreen> {
  late final StaffAccessService _service =
      widget.service ?? StaffAccessService();
  final TextEditingController _codeController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  bool _loadingPreview = true;
  StaffInvitationPreview? _preview;
  StaffEventAccessPreview? _eventPreview;
  String? _previewError;
  bool _submitting = false;
  String? _accessError;

  /// True bila halaman dibuka dari tautan akses SATU event.
  bool get _eventMode => (widget.eventId ?? '').trim().isNotEmpty;

  String get _identifier =>
      _eventMode ? widget.eventId!.trim() : (widget.invitationId ?? '').trim();

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadPreview() async {
    setState(() {
      _loadingPreview = true;
      _previewError = null;
    });
    try {
      if (_eventMode) {
        final preview = await _service.previewEvent(_identifier);
        if (!mounted) return;
        setState(() {
          _eventPreview = preview;
          _loadingPreview = false;
        });
        return;
      }
      final preview = await _service.previewInvitation(_identifier);
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _loadingPreview = false;
      });
    } on StaffAccessException catch (error) {
      if (!mounted) return;
      setState(() {
        _previewError = error.message;
        _loadingPreview = false;
      });
    }
  }

  /// Kode akses: 8 karakter alfanumerik (tanda hubung opsional).
  static String _normalizeCode(String raw) =>
      raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _accessError = null;
    });
    try {
      // Satu tautan event: backend menentukan undangan dari kode akses.
      // Tautan lama: undangan sudah diketahui dari URL.
      final session = _eventMode
          ? await _service.requestEventAccess(
              eventId: _identifier,
              accessCode: _codeController.text,
            )
          : await _service.requestAccess(
              invitationId: _identifier,
              accessCode: _codeController.text,
            );
      if (!mounted) return;
      setState(() => _submitting = false);
      // Baru setelah backend menerima kode, staf diarahkan ke scanner event
      // undangannya (bukan event lain).
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.staffScannerAccess,
        arguments: <String, dynamic>{
          'eventId': session.eventId,
          'eventTitle': session.eventTitle,
        },
      );
    } on StaffAccessException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _accessError = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Akses Staf Event')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: _buildBody(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loadingPreview) {
      return const _StaffAccessSkeleton();
    }
    if (_previewError != null) {
      return _DeniedCard(
        key: const Key('staff-access-denied'),
        title: 'Undangan tidak dapat dibuka',
        message: _previewError!,
        onRetry: _loadPreview,
      );
    }

    final blocked =
        !_eventMode &&
        (_preview!.isRevoked ||
            _preview!.isExpired ||
            _preview!.requiresNewCode);
    final eventTitle = _eventMode
        ? _eventPreview!.eventTitle
        : _preview!.eventTitle;
    final eventDate = _eventMode
        ? _eventPreview!.eventDate
        : _preview!.eventDate;
    final location = _eventMode ? _eventPreview!.location : _preview!.location;
    return Card(
      key: const Key('staff-access-card'),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  backgroundColor: AppTheme.softTerracottaBg,
                  child: Icon(
                    Icons.badge_outlined,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _eventMode ? 'Akses staf event' : 'Undangan staf',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: AppTheme.slateGray,
                        ),
                      ),
                      Text(
                        eventTitle,
                        key: const Key('staff-access-event-title'),
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeBodyLarge,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _eventMode
                  ? 'Masukkan kode akses pribadi Anda untuk membuka scanner '
                        'event ini. Tautan ini dipakai bersama seluruh staf; '
                        'kode akses menentukan akun Anda.'
                  : 'Halo ${_preview!.staffName}, masukkan kode akses yang '
                        'diberikan Organizer untuk membuka scanner event ini.',
              style: TextStyle(
                fontSize: AppTheme.fontSizeLabel,
                color: AppTheme.offBlack,
              ),
            ),
            if (eventDate != null || (location ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  <String>[
                    if (eventDate != null) _formatDate(eventDate),
                    if ((location ?? '').isNotEmpty) location!,
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.slateGray,
                  ),
                ),
              ),
            if (_eventMode && _eventPreview!.activeStaffCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${_eventPreview!.activeStaffCount} staf terdaftar pada event '
                  'ini.',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.slateGray,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (blocked) _buildBlockedNotice(_preview!) else _buildCodeForm(),
            const SizedBox(height: 14),
            Text(
              'Tautan ini tidak memberi akses tanpa kode akses yang valid. '
              'Scanner hanya terbuka untuk event pada tautan ini.',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.slateGray,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeForm() => Form(
    key: _formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextFormField(
          key: const Key('staff-access-code-field'),
          controller: _codeController,
          enabled: !_submitting,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          style: const TextStyle(
            fontSize: AppTheme.fontSizeCardHeading,
            letterSpacing: 3,
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
            LengthLimitingTextInputFormatter(9),
          ],
          decoration: const InputDecoration(
            labelText: 'Kode akses',
            hintText: 'ABCD-EFGH',
            helperText: '8 karakter, tanda hubung opsional',
            prefixIcon: Icon(Icons.key_outlined),
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            final code = _normalizeCode(value ?? '');
            if (code.length != 8) {
              return 'Kode akses terdiri dari 8 karakter.';
            }
            return null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
        if (_accessError != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _accessError!,
              key: const Key('staff-access-error'),
              style: TextStyle(
                fontSize: AppTheme.fontSizeLabel,
                color: AppTheme.errorColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        const SizedBox(height: 14),
        FilledButton.icon(
          key: const Key('staff-access-submit'),
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.qr_code_scanner, size: 18),
          label: Text(_submitting ? 'Memverifikasi...' : 'Masuk ke Scanner'),
        ),
      ],
    ),
  );

  Widget _buildBlockedNotice(StaffInvitationPreview preview) {
    final message = preview.isRevoked
        ? 'Undangan ini sudah dicabut oleh Organizer.'
        : preview.isExpired
        ? 'Undangan ini sudah kedaluwarsa.'
        : 'Undangan ini belum memiliki kode akses.';
    return Container(
      key: const Key('staff-access-blocked'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.softRedBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.errorColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.lock_outline,
                size: 18,
                color: AppTheme.errorColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeLabel,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.errorColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Hubungi Organizer event untuk memperbarui undangan Anda.',
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.offBlack,
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime value) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final local = value.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}

/// Kartu penolakan (tautan salah/undangan tidak ditemukan).
class _DeniedCard extends StatelessWidget {
  const _DeniedCard({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Card(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.gpp_bad_outlined, color: AppTheme.errorColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeBodyLarge,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.errorColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              color: AppTheme.offBlack,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

/// Kerangka pratinjau akses staf: kartu ringkasan undangan dengan avatar,
/// nama event, peran, dan tombol masuk.
class _StaffAccessSkeleton extends StatelessWidget {
  const _StaffAccessSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat pratinjau akses staf',
      child: const SkeletonCard(
        margin: EdgeInsets.symmetric(vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                SkeletonCircle(diameter: 44),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SkeletonLine(height: 15, widthFactor: 0.65),
                      SizedBox(height: 8),
                      SkeletonLine(height: 11, widthFactor: 0.42),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 20),
            Divider(height: 1),
            SizedBox(height: 20),
            SkeletonInfoRow(textWidth: 148),
            SizedBox(height: 12),
            SkeletonInfoRow(textWidth: 120),
            SizedBox(height: 12),
            SkeletonInfoRow(textWidth: 96),
            SizedBox(height: 24),
            SkeletonBox(height: 48, width: double.infinity, radius: 12),
          ],
        ),
      ),
    );
  }
}

