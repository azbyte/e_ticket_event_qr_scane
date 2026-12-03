/// Bagian "Staf Panitia" pada tab Ringkasan detail event Organizer.
///
/// Alur sesuai kebutuhan lapangan:
/// 1. Organizer menekan **Tambah Staf** dan hanya mengisi nama staf.
/// 2. Backend membuat kode akses unik untuk staf tersebut.
/// 3. Satu **tautan akses staf** untuk seluruh staf event ditampilkan langsung
///    di bagian ini (bukan di menu titik tiga) dan dapat disalin sekali klik.
/// 4. Organizer membagikan tautan yang sama ke semua staf; setiap staf masuk
///    dengan kode akses miliknya.
/// 5. Organizer dapat menyalin kode per staf, membuat kode baru, mencabut akses,
///    dan mengunduh daftar staf sebagai CSV (`No, Nama, Kode Akses`).
///
/// Staf tidak diberi pengaturan izin di sini: staf hanya melakukan registrasi
/// dan pemindaian dengan kode aksesnya.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../../../../services/organizer_membership/staff_invitation_service.dart';
import '../../membership/add_staff_dialog.dart';
import '../../membership/staff_csv_dialog.dart';
import '../../membership/staff_invitation_csv.dart';
import '../../../../core/navigation/app_dialogs.dart';

class OrganizerStaffSection extends StatefulWidget {
  const OrganizerStaffSection({
    super.key,
    required this.eventId,
    required this.eventTitle,
    this.invitationService,
  });

  final String eventId;
  final String eventTitle;

  /// Dapat diinjeksi untuk pengujian; default memakai service produksi.
  final StaffInvitationService? invitationService;

  @override
  State<OrganizerStaffSection> createState() => _OrganizerStaffSectionState();
}

class _OrganizerStaffSectionState extends State<OrganizerStaffSection> {
  late final StaffInvitationService _service =
      widget.invitationService ?? StaffInvitationService();

  List<StaffInvitation> _staff = const <StaffInvitation>[];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OrganizerStaffSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventId != widget.eventId) _load();
  }

  Future<void> _load() async {
    if (widget.eventId.trim().isEmpty) {
      setState(() {
        _isLoading = false;
        _error = 'Event belum dipilih sehingga daftar staf tidak dapat dimuat.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final staff = await _service.list(widget.eventId);
      if (!mounted) return;
      setState(() => _staff = staff);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _error = describeStaffInvitationError(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addStaff() async {
    final invitation = await showAddStaffDialog(
      context,
      eventId: widget.eventId,
      eventTitle: widget.eventTitle,
      service: _service,
    );
    if (invitation == null || !mounted) return;
    await _load();
    if (!mounted) return;
    final code = invitation.accessCode;
    _notify(
      code == null
          ? 'Staf ${invitation.staffName} berhasil ditambahkan.'
          : 'Staf ${invitation.staffName} ditambahkan · Kode akses: $code',
      success: true,
    );
  }

  Future<void> _exportCsv() async {
    final rows = distributableStaff(_staff);
    if (rows.isEmpty) {
      _notify(
        'Belum ada staf dengan kode akses aktif untuk diekspor.',
        success: false,
      );
      return;
    }
    await showStaffCsvDialog(
      context,
      eventTitle: widget.eventTitle,
      fileName: staffCsvFileName(widget.eventTitle),
      csv: buildStaffCsv(rows),
      rowCount: rows.length,
    );
  }

  Future<void> _copy(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    _notify('$label disalin.', success: true);
  }

  /// Tautan akses staf untuk SELURUH staf event ini.
  ///
  /// Nilainya sama untuk semua staf (backend mengirim `invite_url` per event);
  /// bila daftar belum dimuat, tautan disusun dari id event agar Organizer tetap
  /// dapat membagikannya sebelum menambah staf.
  String? get _accessLink {
    for (final invitation in _staff) {
      final url = invitation.inviteUrl?.trim();
      if (url != null && url.isNotEmpty) return url;
    }
    return AppConfig.publicStaffEventAccessUrl(widget.eventId);
  }

  Future<void> _copyAccessLink() async {
    final link = _accessLink;
    if (link == null) {
      _notify(
        'Tautan akses staf belum dapat dibuat. Muat ulang halaman ini.',
        success: false,
      );
      return;
    }
    await _copy(link, 'Tautan akses staf');
  }

  Future<void> _regenerate(StaffInvitation invitation) async {
    final confirmed = await _confirm(
      title: 'Buat kode akses baru?',
      message:
          'Kode akses lama ${invitation.staffName} langsung tidak berlaku dan '
          'undangan berlaku kembali selama 7 hari.',
      confirmLabel: 'Buat Kode Baru',
    );
    if (confirmed != true || !mounted) return;
    try {
      final updated = await _service.regenerate(
        eventId: widget.eventId,
        invitationId: invitation.id,
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      final code = updated.accessCode;
      _notify(
        code == null
            ? 'Kode akses baru dibuat.'
            : 'Kode akses baru ${updated.staffName}: $code',
        success: true,
      );
    } on Exception catch (error) {
      if (!mounted) return;
      _notify(describeStaffInvitationError(error), success: false);
    }
  }

  Future<void> _revoke(StaffInvitation invitation) async {
    final confirmed = await _confirm(
      title: 'Cabut akses staf?',
      message:
          'Akses ${invitation.staffName} ke scanner event ini langsung dicabut '
          'dan kode aksesnya tidak dapat dipakai lagi.',
      confirmLabel: 'Cabut',
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    try {
      await _service.revoke(
        eventId: widget.eventId,
        invitationId: invitation.id,
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      _notify('Akses ${invitation.staffName} dicabut.', success: true);
    } on Exception catch (error) {
      if (!mounted) return;
      _notify(describeStaffInvitationError(error), success: false);
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) {
    return showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: AppTheme.errorColor)
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  void _notify(String message, {required bool success}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? null : AppTheme.softRedBg,
        duration: Duration(seconds: success ? 3 : 6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('event-staff-section'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Staf Panitia',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                if (_staff.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.softTerracottaBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_staff.length} staf',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Kelola staf pemindai tiket tanpa akun.',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.slateGray,
              ),
            ),
            _buildAccessLink(),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  key: const Key('event-staff-invite-open'),
                  onPressed: _isLoading ? null : _addStaff,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: const Text('Tambah Staf'),
                ),
                OutlinedButton.icon(
                  key: const Key('staff-csv-download'),
                  onPressed: _isLoading ? null : _exportCsv,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Unduh CSV'),
                ),
              ],
            ),
            ..._buildContent(context),
          ],
        ),
      ),
    );
  }

  /// Kartu tautan akses staf: satu tautan untuk seluruh staf event.
  ///
  /// Ditampilkan langsung (bukan di menu titik tiga) agar Organizer tidak perlu
  /// mencari, dan dapat disalin sekali klik untuk dibagikan ke semua staf.
  Widget _buildAccessLink() {
    final link = _accessLink;
    return Container(
      key: const Key('staff-access-link-card'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.subtleGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.link, size: 16, color: AppTheme.primaryColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Tautan akses staf',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.offBlack,
                  ),
                ),
              ),
              IconButton(
                key: const Key('staff-access-link-copy'),
                tooltip: 'Salin tautan akses staf',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                onPressed: link == null ? null : _copyAccessLink,
                icon: const Icon(Icons.copy, size: 16),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: link == null
                ? Text(
                    'Tautan belum tersedia.',
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.slateGray,
                    ),
                  )
                : SelectableText(
                    link,
                    key: const Key('staff-access-link'),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.slateGray,
                    ),
                  ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: EdgeInsets.only(right: 8),
            child: Text(
              'Masuk memakai kode akses masing-masing staf.',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.slateGray,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Isi bagian: indikator muat, pesan gagal, atau daftar staf.
  ///
  /// Bila belum ada staf, tidak ada baris yang dirender (bagian tetap kosong)
  /// sesuai kebutuhan: daftar hanya muncul setelah staf ditambahkan.
  List<Widget> _buildContent(BuildContext context) {
    if (_isLoading) {
      return const <Widget>[
        SizedBox(height: 14),
        _StaffListSkeleton(),
      ];
    }
    if (_error != null) {
      return <Widget>[
        const SizedBox(height: 12),
        Container(
          key: const Key('staff-load-error'),
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.softRedBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppTheme.errorColor.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                Icons.error_outline,
                size: 16,
                color: AppTheme.errorColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Daftar staf gagal dimuat: $_error',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.errorColor,
                  ),
                ),
              ),
              TextButton(
                key: const Key('staff-retry'),
                onPressed: _load,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ];
    }
    if (_staff.isEmpty) return const <Widget>[];
    return <Widget>[
      const SizedBox(height: 14),
      for (var index = 0; index < _staff.length; index++)
        Padding(
          padding: EdgeInsets.only(bottom: index == _staff.length - 1 ? 0 : 8),
          child: _StaffRow(
            number: index + 1,
            invitation: _staff[index],
            onCopyCode: (code) => _copy(code, 'Kode akses'),
            onRegenerate: () => _regenerate(_staff[index]),
            onRevoke: () => _revoke(_staff[index]),
          ),
        ),
    ];
  }
}

/// Satu baris staf: nomor urut, nama, kode akses, status, dan aksi.
class _StaffRow extends StatelessWidget {
  const _StaffRow({
    required this.number,
    required this.invitation,
    required this.onCopyCode,
    required this.onRegenerate,
    required this.onRevoke,
  });

  final int number;
  final StaffInvitation invitation;
  final ValueChanged<String> onCopyCode;
  final VoidCallback onRegenerate;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final code = invitation.accessCode;
    final inactive = invitation.isRevoked || invitation.isExpired;
    return Container(
      key: Key('staff-row-${invitation.id}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(
        color: inactive ? AppTheme.warmLightGray : AppTheme.softTerracottaBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.subtleGray),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.pureWhite,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.subtleGray),
            ),
            child: Text(
              '$number',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                fontWeight: FontWeight.w500,
                color: AppTheme.slateGray,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  invitation.staffName,
                  key: Key('staff-name-${invitation.id}'),
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeBody,
                    fontWeight: FontWeight.w600,
                    color: inactive ? AppTheme.slateGray : AppTheme.offBlack,
                  ),
                ),
                const SizedBox(height: 2),
                if (code == null)
                  Text(
                    'Kode akses tidak tersedia — buat kode baru.',
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.slateGray,
                    ),
                  )
                else
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: SelectableText(
                          code,
                          key: Key('staff-code-${invitation.id}'),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: AppTheme.fontSizeBody,
                            letterSpacing: 1.6,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'monospace',
                            color: inactive
                                ? AppTheme.slateGray
                                : AppTheme.primaryColor,
                          ),
                        ),
                      ),
                      IconButton(
                        key: Key('staff-copy-code-${invitation.id}'),
                        tooltip: 'Salin kode akses',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => onCopyCode(code),
                        icon: const Icon(Icons.copy, size: 16),
                      ),
                    ],
                  ),
                _StaffStatusLine(invitation: invitation),
              ],
            ),
          ),
          PopupMenuButton<String>(
            key: Key('staff-menu-${invitation.id}'),
            tooltip: 'Aksi staf',
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (value) {
              switch (value) {
                case 'regenerate':
                  onRegenerate();
                case 'revoke':
                  onRevoke();
              }
            },
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'regenerate',
                child: Text('Buat kode baru'),
              ),
              PopupMenuItem<String>(
                value: 'revoke',
                enabled: !invitation.isRevoked,
                child: Text(
                  'Cabut akses',
                  style: TextStyle(color: AppTheme.errorColor),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Status + masa berlaku staf pada satu baris.
class _StaffStatusLine extends StatelessWidget {
  const _StaffStatusLine({required this.invitation});

  final StaffInvitation invitation;

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color color;
    if (invitation.isRevoked) {
      label = 'Akses dicabut';
      color = AppTheme.errorColor;
    } else if (invitation.isExpired) {
      label = 'Kode kedaluwarsa';
      color = AppTheme.warningColor;
    } else if (invitation.isAccepted) {
      label = 'Aktif';
      color = AppTheme.successColor;
    } else {
      label = 'Siap dipakai';
      color = AppTheme.warningColor;
    }
    final expiresAt = invitation.expiresAt;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        expiresAt == null || invitation.isRevoked || invitation.isExpired
            ? label
            : '$label · berlaku s.d. ${_formatDate(expiresAt)}',
        style: TextStyle(
          fontSize: AppTheme.fontSizeCaption,
          fontWeight: FontWeight.w600,
          color: color,
        ),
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

/// Kerangka daftar staf di dalam bagian staf pada detail event.
///
/// Dua baris (avatar + nama + peran) dengan tinggi yang sama seperti baris staf
/// asli, sehingga bagian tidak melompat saat data staf muncul.
class _StaffListSkeleton extends StatelessWidget {
  const _StaffListSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat daftar staf',
      child: const Column(
        children: <Widget>[
          SkeletonListTile(
            padding: EdgeInsets.symmetric(vertical: 10),
          ),
          SizedBox(height: 6),
          SkeletonListTile(
            padding: EdgeInsets.symmetric(vertical: 10),
          ),
        ],
      ),
    );
  }
}

