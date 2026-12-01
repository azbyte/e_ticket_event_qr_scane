/// Event moderation and global event management screen (admin) — PRD sections 6.3, 7.6 B, FR-12, FR-16, FR-86.
///
/// Complete moderation workflow (approve, request revision, reject, suspend),
/// global event monitoring, detail inspection, and review notes tracking.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/event/event_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_audit_log_service.dart';
import '../../../services/organizer_events/organizer_event_contract.dart';
import '../../../services/organizer_events/organizer_event_repository.dart';
import '../../../services/organizer_events/organizer_event_repository_factory.dart';
import '../../../services/organizer_events/mock_organizer_event_repository.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class EventModerationScreen extends StatefulWidget {
  const EventModerationScreen({
    super.key,
    this.repository,
    this.embedded = false,
  });

  final OrganizerEventRepository? repository;

  /// `true` bila halaman dirender sebagai tab (kerangka halaman sudah
  /// disediakan `AdminTabController`).
  final bool embedded;

  /// Reset mock events ke kondisi default awal (berguna untuk testing).
  static void resetMockEvents() {
    MockOrganizerEventRepository.resetShared();
  }

  @override
  State<EventModerationScreen> createState() => _EventModerationScreenState();
}

class _EventModerationScreenState extends State<EventModerationScreen> {
  late final OrganizerEventRepository _repository;
  List<EventModel> _events = const <EventModel>[];
  bool _isLoading = true;
  String? _loadError;
  // Admin memantau status moderasi platform; publikasi tetap otomatis
  // dan tidak menunggu persetujuan manual Admin (C-02, FR-12, FR-16, FR-86).
  String _filter = OrganizerEventStatus.pendingReview;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? createOrganizerEventRepository();
    _loadEvents();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final events = await _repository.listPlatformEvents();
      if (mounted) setState(() => _events = events);
    } on Exception catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Identitas aktor audit log dari sesi aktif (bukan konstanta).
  ///
  /// Pada mode API audit log ditulis backend, sehingga nilai ini hanya dipakai
  /// jalur demo. Widget test tanpa `AuthProvider` tetap aman karena fallback
  /// dipakai bila provider tidak tersedia.
  ({String id, String name}) _actorIdentity() {
    try {
      final user = context.read<AuthProvider>().user;
      if (user != null) {
        return (id: user.id ?? '', name: user.name);
      }
    } catch (_) {
      // Provider tidak tersedia (mis. widget test): gunakan fallback.
    }
    return (id: '', name: 'Admin Platform');
  }

  Future<void> _suspendEvent(EventModel event, String note) async {
    try {
      await _repository.simulatePlatformModeration(
        eventId: event.id,
        status: OrganizerEventStatus.suspended,
        note: note,
      );
      if (AppConfig.mockMode) {
        final actor = _actorIdentity();
        await AdminAuditLogService.instance.logAction(
          actorId: actor.id,
          actorName: actor.name,
          action: 'EVENT_SUSPENDED',
          entityType: 'EVENT',
          entityId: event.id,
          reason: note,
          details: 'Penangguhan simulasi untuk event "${event.title}".',
          metadata: {
            'title': event.title,
            'status': OrganizerEventStatus.suspended,
          },
        );
      }
      await _loadEvents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Event "${event.title}" telah ditangguhkan.')),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Perubahan event gagal disimpan: $error')),
        );
      }
    }
  }

  Future<void> _restoreEvent(EventModel event, [String? note]) async {
    final reasonNote = note ?? 'Dipulihkan oleh Super Admin';
    try {
      await _repository.simulatePlatformModeration(
        eventId: event.id,
        status: OrganizerEventStatus.published,
        note: reasonNote,
      );
      if (AppConfig.mockMode) {
        final actor = _actorIdentity();
        await AdminAuditLogService.instance.logAction(
          actorId: actor.id,
          actorName: actor.name,
          action: 'EVENT_RESTORED',
          entityType: 'EVENT',
          entityId: event.id,
          reason: reasonNote,
          details: 'Memulihkan event "${event.title}" ke status tayang/published.',
          metadata: {
            'title': event.title,
            'status': OrganizerEventStatus.published,
          },
        );
      }
      await _loadEvents();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Event "${event.title}" telah dipulihkan ke status tayang.')),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Perubahan event gagal disimpan: $error')),
        );
      }
    }
  }

  void _showRestoreDialog(EventModel event) {
    final reasonController = TextEditingController(text: 'Dipulihkan oleh Super Admin');
    final formKey = GlobalKey<FormState>();

    showAppDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Colors.green),
            SizedBox(width: 8),
            Text('Pulihkan Event?'),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Event yang dipulihkan akan kembali tayang dan menerima pesanan tiket.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: reasonController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alasan Pemulihan Event *',
                  hintText: 'Cth: Klarifikasi selesai / dokumen legalitas telah diverifikasi',
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 5) {
                    return 'Alasan pemulihan wajib diisi minimal 5 karakter.';
                  }
                  return null;
                },
              ),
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
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(ctx);
              await _restoreEvent(event, reasonController.text.trim());
            },
            child: const Text('Pulihkan Event'),
          ),
        ],
      ),
    );
  }

  void _showSuspendDialog(EventModel event) {
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showAppDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Tangguhkan Event?'),
          ],
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sesuai FR-88, penangguhan event WAJIB mencatat alasan penangguhan ke AuditLog:',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: reasonController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Alasan Penangguhan Event *',
                  hintText: 'Cth: Terjadi kendala keamanan tempat / investigasi kecurangan tiket...',
                  border: OutlineInputBorder(),
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 5) {
                    return 'Alasan penangguhan wajib diisi minimal 5 karakter.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(ctx);
              await _suspendEvent(event, reasonController.text.trim());
            },
            child: const Text('Tangguhkan Event'),
          ),
        ],
      ),
    );
  }

  void _showDetailModal(EventModel event) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      event.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  _buildBadge(event.status),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Penyelenggara: ${event.organizerName ?? event.organizerId}',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Kontak: ${event.contactInfo ?? "-"}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const Divider(height: 24),
              const Text(
                'Deskripsi Acara:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(event.description ?? 'Tidak ada deskripsi acara.'),
              const SizedBox(height: 16),
              const Text(
                'Jadwal & Lokasi:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Mulai: ${event.startDateTime.day}/${event.startDateTime.month}/${event.startDateTime.year} ${event.startDateTime.hour}:${event.startDateTime.minute.toString().padLeft(2, '0')}',
              ),
              Text(
                'Selesai: ${event.endDateTime.day}/${event.endDateTime.month}/${event.endDateTime.year} ${event.endDateTime.hour}:${event.endDateTime.minute.toString().padLeft(2, '0')}',
              ),
              Text('Format: ${event.eventType.toUpperCase()}'),
              Text('Lokasi: ${event.location ?? "Online"}'),
              if (event.publicUrl != null) ...[
                const SizedBox(height: 8),
                Text(
                  'URL Publik: ${event.publicUrl}',
                  style: const TextStyle(color: Color(0xFFC94426), fontSize: 12),
                ),
              ],
              if (event.reviewNote != null && event.reviewNote!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alasan penangguhan terakhir:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        event.reviewNote!,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup Detail'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allEvents = _events;

    final query = _searchController.text.trim().toLowerCase();
    final events = allEvents.where((e) {
      // Filter status
      bool matchStatus;
      if (_filter == 'all') {
        matchStatus = true;
      } else if (_filter == OrganizerEventStatus.published) {
        matchStatus =
            e.status == OrganizerEventStatus.published ||
            e.status == OrganizerEventStatus.approved;
      } else {
        matchStatus = e.status == _filter;
      }

      if (!matchStatus) return false;

      // Filter search
      if (query.isNotEmpty) {
        return e.title.toLowerCase().contains(query) ||
            (e.category?.toLowerCase().contains(query) ?? false) ||
            (e.organizerName?.toLowerCase().contains(query) ?? false) ||
            (e.location?.toLowerCase().contains(query) ?? false);
      }

      return true;
    }).toList();

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: Column(
            children: <Widget>[
              // Judul halaman, pencarian, dan filter berada di atas daftar agar
              // mudah dijangkau tanpa menggulir.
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
                    const AdminPageHeader(
                      title: 'Moderasi & Event Platform',
                      subtitle:
                          'Pantau status publikasi event, tangguhkan, atau '
                          'pulihkan event yang bermasalah.',
                    ),
                    const SizedBox(height: 14),
                    AdminSearchField(
                      controller: _searchController,
                      hintText:
                          'Cari judul event, kategori, penyelenggara...',
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    // Filter Chips (FR-86, FR-12)
                    // Filter Chips (FR-86, FR-12)
                    AdminFilterChipBar(
                      children: <Widget>[
                        AdminFilterChip(
                          label: 'Menunggu Review',
                          selected:
                              _filter == OrganizerEventStatus.pendingReview,
                          onSelected: (_) => setState(
                            () => _filter = OrganizerEventStatus.pendingReview,
                          ),
                        ),
                        AdminFilterChip(
                          label: 'Butuh Revisi',
                          selected:
                              _filter ==
                              OrganizerEventStatus.revisionRequested,
                          onSelected: (_) => setState(
                            () => _filter =
                                OrganizerEventStatus.revisionRequested,
                          ),
                        ),
                        AdminFilterChip(
                          label: 'Disetujui/Tayang',
                          selected: _filter == OrganizerEventStatus.published,
                          onSelected: (_) => setState(
                            () => _filter = OrganizerEventStatus.published,
                          ),
                        ),
                        AdminFilterChip(
                          label: 'Ditangguhkan',
                          selected: _filter == OrganizerEventStatus.suspended,
                          onSelected: (_) => setState(
                            () => _filter = OrganizerEventStatus.suspended,
                          ),
                        ),
                        AdminFilterChip(
                          label: 'Ditolak',
                          selected: _filter == OrganizerEventStatus.rejected,
                          onSelected: (_) => setState(
                            () => _filter = OrganizerEventStatus.rejected,
                          ),
                        ),
                        AdminFilterChip(
                          label: 'Semua Event',
                          selected: _filter == 'all',
                          onSelected: (_) => setState(() => _filter = 'all'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Events List
              Expanded(
                child: _isLoading
                    ? const AdminLoadingView(message: 'Memuat data event...')
                    : _loadError != null
                    ? AdminErrorView(
                        title: 'Gagal memuat event',
                        message: _loadError!,
                        onRetry: _loadEvents,
                      )
                    : events.isEmpty
                    ? const AdminEmptyView(
                        icon: Icons.event_busy,
                        title: 'Tidak ada event pada filter ini',
                        message:
                            'Ubah filter status atau kata kunci pencarian '
                            'untuk melihat event lain.',
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 32),
                        itemCount: events.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) =>
                            _buildEventCard(events[index]),
                      ),
              ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) return content;
    return AdminShell(brandHeader: true, child: content);
  }

  Widget _buildEventCard(EventModel item) {
    final isPublished =
        item.status == OrganizerEventStatus.published ||
        item.status == OrganizerEventStatus.approved;
    final isSuspended = item.status == OrganizerEventStatus.suspended;

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                    height: 1.3,
                    letterSpacing: -0.2,
                    color: AppTheme.offBlack,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _buildBadge(item.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Kategori: ${item.category ?? "Umum"} • Format: '
            '${item.eventType.toUpperCase()} • Penyelenggara: '
            '${item.organizerName ?? item.organizerId}',
            style: const TextStyle(
              fontSize: 12,
              height: 1.35,
              color: AppTheme.slateGray,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.description ?? 'Tidak ada deskripsi acara.',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppTheme.offBlack,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.place_outlined,
                  size: 14,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.location ?? 'Online Event',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    color: AppTheme.slateGray,
                  ),
                ),
              ),
            ],
          ),

          // Penangguhan reason
          if (item.reviewNote != null && item.reviewNote!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.softAmberBg.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Alasan: "${item.reviewNote}"',
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: AppTheme.warningColor,
                ),
              ),
            ),
          ],

          const Divider(height: 24),

          // Moderation Actions Row
          Row(
            children: <Widget>[
              TextButton.icon(
                icon: const Icon(Icons.info_outline, size: 16),
                label: const Text('Detail'),
                onPressed: () => _showDetailModal(item),
              ),
              const Spacer(),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: <Widget>[
                  if (isPublished)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorColor,
                        side: const BorderSide(color: AppTheme.errorColor),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _showSuspendDialog(item),
                      child: const Text('Tangguhkan'),
                    ),
                  if (isSuspended)
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.successColor,
                        side: const BorderSide(color: AppTheme.successColor),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _showRestoreDialog(item),
                      child: const Text('Pulihkan'),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(String status) {
    final AdminTone tone;
    switch (status) {
      case OrganizerEventStatus.published:
      case OrganizerEventStatus.approved:
        tone = AdminTone.success;
      case OrganizerEventStatus.suspended:
      case OrganizerEventStatus.rejected:
        tone = AdminTone.danger;
      case OrganizerEventStatus.pendingReview:
      case OrganizerEventStatus.revisionRequested:
        tone = AdminTone.warning;
      default:
        tone = AdminTone.neutral;
    }

    return AdminStatusChip(
      label: OrganizerEventStatus.label(status),
      tone: tone,
    );
  }
}

