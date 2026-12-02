/// Team and staff membership management screen (FR-60â€“65).
///
/// Manages Owner and Staff member listing, invite dispatch, 7-day expiration,
/// acceptance, granular permission checkboxes, and access revocation per PRD.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_membership/organizer_membership_service.dart';
import '../../../services/organizer_membership/staff_invitation_service.dart';
import '../../../services/organizer_operations/organizer_permission.dart';
import '../shell/organizer_shell.dart';
import 'add_staff_dialog.dart';
import 'staff_csv_dialog.dart';
import 'staff_invitation_csv.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/skeleton/skeleton.dart';

class TeamManagementScreen extends StatefulWidget {
  const TeamManagementScreen({
    super.key,
    this.eventId = '',
    this.eventTitle = 'Event',
    this.membershipService,
    this.invitationService,
  });

  final String eventId;
  final String eventTitle;

  /// Dapat diinjeksi untuk pengujian; default memakai service produksi.
  final OrganizerMembershipService? membershipService;
  final StaffInvitationService? invitationService;

  @override
  State<TeamManagementScreen> createState() => _TeamManagementScreenState();
}

class _TeamManagementScreenState extends State<TeamManagementScreen> {
  late final OrganizerMembershipService _service =
      widget.membershipService ?? OrganizerMembershipService.instance;
  late final StaffInvitationService _invitationService =
      widget.invitationService ?? StaffInvitationService();
  List<EventMemberModel> _members = [];
  List<StaffInvitation> _invitations = [];
  bool _isLoading = true;
  String? _loadError;

  /// Kesalahan khusus daftar staf/kode akses. Dipisahkan dari [_loadError]
  /// agar anggota lama tetap tampil, tetapi kegagalan fitur staf tidak
  /// disembunyikan (Organizer harus tahu kenapa kode akses tidak muncul).
  String? _invitationError;
  String _filter = 'all'; // all, invitations, staff, owner

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  /// Muat anggota aktif dan undangan staf (nama + kode akses) sekaligus.
  Future<void> _loadMembers() async {
    if (widget.eventId.trim().isEmpty) {
      setState(() {
        _isLoading = false;
        _loadError =
            'Event belum dipilih. Buka halaman ini dari detail event agar '
            'staf dapat ditambahkan.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _loadError = null;
      _invitationError = null;
    });
    try {
      final members = await _service.listMembers(
        widget.eventId,
        eventTitle: widget.eventTitle,
      );
      List<StaffInvitation> invitations = const <StaffInvitation>[];
      String? invitationError;
      try {
        invitations = await _invitationService.list(widget.eventId);
      } on Exception catch (error) {
        // Anggota lama tetap ditampilkan, tetapi kegagalan daftar staf
        // dilaporkan pada banner terpisah supaya tidak tampak seperti
        // "belum ada staf" padahal server gagal memuat.
        invitations = const <StaffInvitation>[];
        invitationError = _describeStaffError(error);
      }
      if (!mounted) return;
      setState(() {
        _members = members;
        _invitations = invitations;
        _invitationError = invitationError;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Tambah staf: Organizer hanya mengisi nama, tanpa mengatur izin.
  ///
  /// Izin staf ditetapkan backend (view event, scan, check-in) karena staf
  /// hanya melakukan registrasi/pemindaian dengan kode aksesnya.
  Future<void> _showInviteStaffDialog() async {
    final invitation = await showAddStaffDialog(
      context,
      eventId: widget.eventId,
      eventTitle: widget.eventTitle,
      service: _invitationService,
    );
    if (invitation == null || !mounted) return;
    await _loadMembers();
    if (!mounted) return;
    final code = invitation.accessCode;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          code == null
              ? 'Staf ${invitation.staffName} berhasil ditambahkan.'
              : 'Staf ${invitation.staffName} ditambahkan · Kode akses: $code',
        ),
        backgroundColor: Colors.green.shade800,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  /// Unduh daftar staf (No, Nama, Kode Akses) sebagai CSV.
  Future<void> _exportStaffCsv() async {
    final rows = distributableStaff(_invitations);
    if (rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada staf dengan kode akses aktif untuk diekspor.',
          ),
        ),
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

  Future<void> _copyValue(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label disalin ke clipboard.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// Tautan akses staf untuk SELURUH staf event ini (satu tautan per event).
  ///
  /// Backend mengirim `invite_url` yang sama untuk semua staf event; bila daftar
  /// belum dimuat, tautan disusun dari id event.
  String? get _accessLink {
    for (final invitation in _invitations) {
      final url = invitation.inviteUrl?.trim();
      if (url != null && url.isNotEmpty) return url;
    }
    return AppConfig.publicStaffEventAccessUrl(widget.eventId);
  }

  Future<void> _copyAccessLink() async {
    final link = _accessLink;
    if (link == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tautan akses staf belum dapat dibuat. Muat ulang halaman ini.',
          ),
        ),
      );
      return;
    }
    await _copyValue(link, 'Tautan akses staf');
  }

  /// Tampilkan kode akses + tautan undangan yang baru dibuat/diperbarui.
  ///
  /// Kode akses hanya dapat dilihat pada halaman ini (endpoint dilindungi
  /// kepemilikan event). Staf tetap harus memasukkan kode pada tautan; tautan
  /// sendiri tidak memberi akses scanner.
  Future<void> _showInvitationResult(StaffInvitation invitation) async {
    final code = invitation.accessCode ?? '-';
    final link = invitation.inviteUrl ?? '-';
    await showAppDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('staff-invitation-result-dialog'),
        title: Row(
          children: <Widget>[
            Icon(Icons.mark_email_read_outlined, color: AppTheme.primaryColor),
            SizedBox(width: 8),
            Expanded(child: Text('Staf Ditambahkan')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Staf ${invitation.staffName} berhasil ditambahkan. Bagikan '
                'kode akses staf ini, dan tautan akses yang sama dapat dipakai '
                'seluruh staf event.',
                style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
              ),
              const SizedBox(height: 14),
              _InvitationValueRow(
                label: 'Nama staf',
                value: invitation.staffName,
                valueKey: const Key('staff-invitation-result-name'),
              ),
              const SizedBox(height: 10),
              _InvitationValueRow(
                label: 'Kode akses',
                value: code,
                valueKey: const Key('staff-invitation-result-code'),
                emphasize: true,
                onCopy: invitation.accessCode == null
                    ? null
                    : () => _copyValue(code, 'Kode akses'),
              ),
              const SizedBox(height: 10),
              _InvitationValueRow(
                label: 'Tautan akses staf (semua staf)',
                value: link,
                valueKey: const Key('staff-invitation-result-link'),
                onCopy: invitation.inviteUrl == null
                    ? null
                    : () => _copyValue(link, 'Tautan akses staf'),
              ),
              if (invitation.expiresAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Berlaku sampai ${_formatDate(invitation.expiresAt!)}. '
                    'Staf memasukkan kode akses pada tautan untuk membuka '
                    'scanner event ini.',
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.slateGray,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
          if (invitation.accessCode != null && invitation.inviteUrl != null)
            FilledButton.icon(
              key: const Key('staff-invitation-copy-both'),
              onPressed: () => _copyValue(
                'Nama: ${invitation.staffName}\n'
                    'Kode akses: ${invitation.accessCode}\n'
                    'Tautan: ${invitation.inviteUrl}',
                'Detail undangan',
              ),
              icon: const Icon(Icons.copy_all, size: 18),
              label: const Text('Salin Semua'),
            ),
        ],
      ),
    );
  }

  Future<void> _regenerateInvitation(StaffInvitation invitation) async {
    final nameController = TextEditingController(
      text: invitation.staffName == 'Staf' ? '' : invitation.staffName,
    );
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Buat Kode Akses Baru?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Kode akses lama akan langsung tidak berlaku dan undangan '
              'berlaku kembali selama 7 hari.',
              style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('staff-invitation-regenerate-name'),
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama staf',
                helperText: 'Dapat diperbarui untuk undangan lama',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('staff-invitation-regenerate-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Buat Kode Baru'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final name = nameController.text.trim();
    // `nameController` tidak di-dispose di sini: route dialog masih beranimasi
    // keluar dan TextField-nya masih memakai controller tersebut.
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await _invitationService.regenerate(
        eventId: widget.eventId,
        invitationId: invitation.id,
        name: name,
      );
      if (!mounted) return;
      await _loadMembers();
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Kode akses baru dibuat. Kode lama tidak berlaku.'),
        ),
      );
      await _showInvitationResult(updated);
    } on Exception catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Kode akses gagal diperbarui: $error')),
        );
      }
    }
  }

  Future<void> _revokeInvitation(StaffInvitation invitation) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cabut Akses Staf?'),
        content: Text(
          'Akses ${invitation.staffName} ke scanner event ini akan langsung '
          'dicabut dan kode aksesnya tidak dapat dipakai lagi.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cabut'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _invitationService.revoke(
        eventId: widget.eventId,
        invitationId: invitation.id,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Akses staf ${invitation.staffName} dicabut.')),
      );
      await _loadMembers();
    } on Exception catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Akses staf gagal dicabut: $error')),
        );
      }
    }
  }

  /// Pesan kegagalan yang layak dibaca Organizer (tanpa prefix kelas exception).
  static String _describeStaffError(Object error) {
    if (error is AppException) {
      final message = error.message.trim();
      return message.isEmpty ? 'Staf gagal ditambahkan. Coba lagi.' : message;
    }
    final text = error.toString();
    return text.startsWith('Exception: ')
        ? text.substring('Exception: '.length)
        : text;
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

  void _showEditPermissionsDialog(EventMemberModel member) {
    final Set<OrganizerPermission> tempPermissions = Set.from(
      member.permissions,
    );

    showAppDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Edit Izin â€¢ ${member.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Atur hak akses staf pada event "${widget.eventTitle}":',
                  style: const TextStyle(fontSize: AppTheme.fontSizeCaption),
                ),
                const SizedBox(height: 12),
                ...OrganizerPermission.values
                    .where((p) => p != OrganizerPermission.assistRegistration)
                    .map((perm) {
                      final isChecked = tempPermissions.contains(perm);
                      return CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          perm.code,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: AppTheme.fontSizeLabel,
                          ),
                        ),
                        subtitle: Text(
                          perm.label,
                          style: const TextStyle(
                            fontSize: AppTheme.fontSizeCaption,
                          ),
                        ),
                        value: isChecked,
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              tempPermissions.add(perm);
                            } else {
                              tempPermissions.remove(perm);
                            }
                          });
                        },
                      );
                    }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(ctx);
                try {
                  final updated = await _service.updatePermissions(
                    eventId: widget.eventId,
                    memberId: member.id,
                    permissions: tempPermissions,
                    userId: member.userId,
                  );
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        updated
                            ? 'Izin staf ${member.name} diperbarui.'
                            : 'Izin staf tidak dapat diperbarui.',
                      ),
                    ),
                  );
                  if (updated) await _loadMembers();
                } on Exception catch (error) {
                  if (mounted) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Izin gagal diperbarui: $error')),
                    );
                  }
                }
              },
              child: const Text('Simpan Izin'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Undangan staf (nama + kode akses) adalah daftar utama; anggota aktif
    // (Owner/staff lama) tetap ditampilkan agar data lama tidak hilang.
    final showInvitations = _filter == 'all' || _filter == 'invitations';
    final invitations = showInvitations
        ? _invitations
        : const <StaffInvitation>[];
    final filteredMembers = _members.where((m) {
      if (_filter == 'owner') return m.isOwner;
      if (_filter == 'staff') return m.isStaff && m.isAccepted;
      return _filter == 'all';
    }).toList();
    final isEmpty = invitations.isEmpty && filteredMembers.isEmpty;
    final activeInvitations = _invitations.where((i) => i.isActive).length;

    return OrganizerShell(
      currentRoute: AppRoutes.organizerTeam,
      title: 'Manajemen Tim & Staf',
      floatingActionButton: widget.eventId.trim().isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('staff-add-fab'),
              icon: const Icon(Icons.person_add),
              label: const Text('Tambahkan Staf'),
              onPressed: _showInviteStaffDialog,
            ),
      child: Column(
        children: [
          // Banner context
          Container(
            color: AppTheme.warmLightGray,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.event, color: AppTheme.primaryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Event Terpilih:',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: AppTheme.neutral,
                        ),
                      ),
                      Text(
                        widget.eventTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBodyLarge,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('staff-csv-download'),
                  tooltip: 'Unduh daftar staf (CSV)',
                  icon: const Icon(Icons.download_outlined),
                  onPressed: _exportStaffCsv,
                ),
              ],
            ),
          ),

          // Tautan akses staf: SATU tautan untuk seluruh staf event ini.
          // Ditampilkan langsung (bukan per kartu staf) agar Organizer cukup
          // membagikan satu tautan dan tidak tertukar antar staf.
          Container(
            key: const Key('staff-access-link-card'),
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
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
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tautan akses staf · satu untuk semua staf',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('staff-access-link-copy'),
                      tooltip: 'Salin tautan akses staf',
                      visualDensity: VisualDensity.compact,
                      onPressed: _copyAccessLink,
                      icon: const Icon(Icons.copy, size: 18),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: SelectableText(
                    _accessLink ?? 'Tautan belum dapat dibuat.',
                    key: const Key('staff-access-link'),
                    maxLines: 2,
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
                    'Bagikan tautan ini ke seluruh staf event. Setiap staf masuk '
                    'dengan kode akses miliknya; tautan saja tidak memberi akses '
                    'scanner.',
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      height: 1.4,
                      color: AppTheme.slateGray,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Filter bar
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text(
                      'Semua (${_invitations.length + _members.length})',
                    ),
                    selected: _filter == 'all',
                    onSelected: (_) => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: const Key('team-filter-invitations'),
                    label: Text('Staf Ditambahkan (${_invitations.length})'),
                    selected: _filter == 'invitations',
                    onSelected: (_) => setState(() => _filter = 'invitations'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(
                      'Staf Aktif (${_members.where((m) => m.isStaff && m.isAccepted).length})',
                    ),
                    selected: _filter == 'staff',
                    onSelected: (_) => setState(() => _filter = 'staff'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Owner Event'),
                    selected: _filter == 'owner',
                    onSelected: (_) => setState(() => _filter = 'owner'),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: <Widget>[
                Icon(Icons.key_outlined, size: 14, color: AppTheme.neutral),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '$activeInvitations staf aktif Â· staf masuk dengan kode '
                    'akses pada tautan akses staf event.',
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.neutral,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_invitationError != null)
            Container(
              key: const Key('staff-invitation-load-error'),
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.error_outline,
                    size: 16,
                    color: Colors.red.shade900,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Daftar staf gagal dimuat: $_invitationError',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: Colors.red.shade900,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadMembers,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),

          const Divider(height: 1),

          // Member List
          Expanded(
            child: _isLoading
                ? const _TeamMemberListSkeleton()
                : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 48),
                          const SizedBox(height: 12),
                          Text(_loadError!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _loadMembers,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.group_off,
                          size: 64,
                          color: AppTheme.textMuted,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Belum ada staf yang ditambahkan pada event ini.',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Gunakan tombol "Tambahkan Staf" untuk membuat nama, '
                          'kode akses, dan tautan undangan staf.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: AppTheme.fontSizeCaption,
                            color: AppTheme.slateGray,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16.0),
                    itemCount: invitations.length + filteredMembers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index < invitations.length) {
                        return _buildInvitationCard(invitations[index]);
                      }
                      final m = filteredMembers[index - invitations.length];
                      return Card(
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: m.isOwner
                                        ? AppTheme.softTerracottaBg
                                        : AppTheme.warmLightGray,
                                    child: Icon(
                                      m.isOwner
                                          ? Icons.workspace_premium
                                          : Icons.badge,
                                      color: m.isOwner
                                          ? AppTheme.primaryColor
                                          : AppTheme.offBlack,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize:
                                                AppTheme.fontSizeBodyLarge,
                                          ),
                                        ),
                                        Text(
                                          m.email,
                                          style: TextStyle(
                                            fontSize: AppTheme.fontSizeCaption,
                                            color: AppTheme.neutral,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  _buildStatusBadge(m),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: m.isOwner
                                    ? [
                                        Chip(
                                          label: Text(
                                            'Full Access (Owner)',
                                            style: TextStyle(
                                              fontSize:
                                                  AppTheme.fontSizeCaption,
                                              color: AppTheme.primaryColor,
                                            ),
                                          ),
                                          backgroundColor: AppTheme.softTerracottaBg,
                                          padding: EdgeInsets.zero,
                                        ),
                                      ]
                                    : m.permissions.map((p) {
                                        return Chip(
                                          label: Text(
                                            p.code,
                                            style: TextStyle(
                                              fontSize: AppTheme.fontSizeMicro,
                                              color: AppTheme.offBlack,
                                            ),
                                          ),
                                          backgroundColor: const Color(
                                            0xFFEAEAEA,
                                          ),
                                          padding: EdgeInsets.zero,
                                        );
                                      }).toList(),
                              ),
                              if (!m.isOwner) ...[
                                const Divider(height: 20),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton.icon(
                                      icon: const Icon(
                                        Icons.security,
                                        size: 16,
                                      ),
                                      label: const Text('Edit Izin'),
                                      onPressed: () =>
                                          _showEditPermissionsDialog(m),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      icon: const Icon(
                                        Icons.person_remove,
                                        size: 16,
                                        color: Colors.red,
                                      ),
                                      label: const Text(
                                        'Cabut Akses',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                      onPressed: () async {
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
                                        final confirm = await showAppDialog<bool>(
                                          context: context,
                                          builder: (c) => AlertDialog(
                                            title: const Text(
                                              'Cabut Akses Staf?',
                                            ),
                                            content: Text(
                                              'Apakah Anda yakin ingin mencabut hak staf dari ${m.name}?',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(c, false),
                                                child: const Text('Batal'),
                                              ),
                                              FilledButton(
                                                style: FilledButton.styleFrom(
                                                  backgroundColor: Colors.red,
                                                ),
                                                onPressed: () =>
                                                    Navigator.pop(c, true),
                                                child: const Text('Cabut'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirm == true) {
                                          try {
                                            final revoked = await _service
                                                .revokeAccess(
                                                  eventId: widget.eventId,
                                                  memberId: m.id,
                                                  userId: m.userId,
                                                );
                                            if (!mounted) return;
                                            messenger.showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  revoked
                                                      ? 'Akses ${m.name} dicabut.'
                                                      : 'Akses staf tidak dapat dicabut.',
                                                ),
                                              ),
                                            );
                                            if (revoked) {
                                              await _loadMembers();
                                            }
                                          } on Exception catch (error) {
                                            if (mounted) {
                                              messenger.showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Akses gagal dicabut: $error',
                                                  ),
                                                ),
                                              );
                                            }
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// Kartu undangan staf: nama, kode akses, tautan, status, dan aksi kelola.
  Widget _buildInvitationCard(StaffInvitation invitation) {
    final code = invitation.accessCode;
    return Card(
      key: Key('staff-invitation-${invitation.id}'),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  backgroundColor: AppTheme.softTerracottaBg,
                  child: Icon(
                    Icons.person_pin_circle,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        invitation.staffName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBodyLarge,
                        ),
                      ),
                      Text(
                        invitation.isActive
                            ? 'Staf panitia Â· akses scanner'
                            : 'Akses staf tidak aktif',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: AppTheme.neutral,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildInvitationStatusBadge(invitation),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.subtleGray),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.key, size: 16, color: AppTheme.primaryColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SelectableText(
                      code ?? 'Kode tidak tersedia â€” buat kode baru',
                      key: Key('staff-invitation-code-${invitation.id}'),
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeBodyLarge,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w600,
                        color: code == null ? AppTheme.neutral : AppTheme.offBlack,
                      ),
                    ),
                  ),
                  if (code != null)
                    IconButton(
                      key: Key('staff-invitation-copy-code-${invitation.id}'),
                      tooltip: 'Salin kode akses',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _copyValue(code, 'Kode akses'),
                      icon: const Icon(Icons.copy, size: 18),
                    ),
                ],
              ),
            ),
            if (invitation.permissions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: invitation.permissions
                      .map(
                        (permission) => Chip(
                          label: Text(
                            permission,
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeMicro,
                              color: AppTheme.offBlack,
                            ),
                          ),
                          backgroundColor: AppTheme.warmLightGray,
                          padding: EdgeInsets.zero,
                        ),
                      )
                      .toList(),
                ),
              ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                TextButton.icon(
                  key: Key('staff-invitation-regenerate-${invitation.id}'),
                  icon: const Icon(Icons.autorenew, size: 16),
                  label: const Text('Buat Kode Baru'),
                  onPressed: () => _regenerateInvitation(invitation),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  key: Key('staff-invitation-revoke-${invitation.id}'),
                  icon: const Icon(
                    Icons.person_remove,
                    size: 16,
                    color: Colors.red,
                  ),
                  label: const Text(
                    'Cabut Akses',
                    style: TextStyle(color: Colors.red),
                  ),
                  onPressed: invitation.isRevoked
                      ? null
                      : () => _revokeInvitation(invitation),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvitationStatusBadge(StaffInvitation invitation) {
    final String label;
    final Color color;
    final Color background;
    switch (invitation.status) {
      case 'ACCEPTED':
        label = 'Aktif';
        color = Colors.green;
        background = Colors.green.shade50;
        break;
      case 'REVOKED':
        label = 'Dicabut';
        color = Colors.red;
        background = Colors.red.shade50;
        break;
      case 'EXPIRED':
        label = 'Kedaluwarsa';
        color = Colors.orange;
        background = Colors.orange.shade50;
        break;
      default:
        label = 'Menunggu';
        color = Colors.orange;
        background = Colors.orange.shade50;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: AppTheme.fontSizeCaption,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(EventMemberModel m) {
    if (m.isOwner) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.softTerracottaBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          'Owner',
          style: TextStyle(
            color: AppTheme.primaryColor,
            fontSize: AppTheme.fontSizeCaption,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    if (m.isPending) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Text(
          'Pending (7 Hari)',
          style: TextStyle(
            color: Colors.orange,
            fontSize: AppTheme.fontSizeCaption,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'Aktif (Staff)',
        style: TextStyle(
          color: Colors.green,
          fontSize: AppTheme.fontSizeCaption,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Baris nilai undangan (nama/kode/tautan) dengan tombol salin.
class _InvitationValueRow extends StatelessWidget {
  const _InvitationValueRow({
    required this.label,
    required this.value,
    this.valueKey,
    this.emphasize = false,
    this.onCopy,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final bool emphasize;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(
        label,
        style: TextStyle(
          fontSize: AppTheme.fontSizeCaption,
          color: AppTheme.slateGray,
        ),
      ),
      const SizedBox(height: 2),
      Row(
        children: <Widget>[
          Expanded(
            child: SelectableText(
              value,
              key: valueKey,
              style: TextStyle(
                fontSize: emphasize ? 18 : 12.5,
                letterSpacing: emphasize ? 2 : 0,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
                color: emphasize ? AppTheme.primaryColor : AppTheme.offBlack,
              ),
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Salin $label',
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 18),
            ),
        ],
      ),
    ],
  );
}

/// Kerangka daftar anggota tim: baris anggota dengan avatar, nama, email, dan
/// badge peran — bentuk yang sama seperti daftar anggota asli.
class _TeamMemberListSkeleton extends StatelessWidget {
  const _TeamMemberListSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat anggota tim',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
        ],
      ),
    );
  }
}

