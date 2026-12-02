/// Detail event Organizer dengan subnavigasi Ringkasan, Informasi, dan Tiket.
///
/// Tab Peserta/Tim/Scanner/Laporan/Aktivitas dimiliki Developer 2/3 dan dapat
/// disisipkan lewat [extraTabs] tanpa mengubah file ini.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart' as core;
import '../../../../core/utils/qr_image_exporter.dart';
import '../../../../models/event/event_model.dart';
import '../../../../models/event/ticket_type_model.dart';
import '../../../../providers/auth_provider.dart';
import '../../../../providers/event_provider.dart';
import '../../../../services/organizer_events/organizer_event_contract.dart';
import '../../../../services/organizer_events/organizer_event_fixtures.dart';
import '../../../../services/organizer_events/organizer_event_repository.dart';
import '../../../../services/organizer_events/organizer_event_repository_factory.dart';
import '../../../organizer/screens/event_form_screen.dart';
import '../widgets/organizer_event_status_chip.dart';
import '../widgets/organizer_feedback_view.dart';
import '../widgets/organizer_registered_attendees_section.dart';
import '../widgets/organizer_staff_section.dart';
import '../widgets/organizer_summary_widgets.dart';
import '../widgets/registration_qr_view.dart';
import 'ticket_design_screen.dart';
import 'organizer_event_preview_screen.dart';
import 'organizer_ticket_type_form_screen.dart';
import '../../../../core/navigation/app_dialogs.dart';

/// Tab tambahan yang disediakan domain lain (mis. Peserta, Tim, Scanner).
class OrganizerEventExtraTab {
  const OrganizerEventExtraTab({required this.label, required this.builder});

  final String label;
  final WidgetBuilder builder;
}

class OrganizerEventDetailScreen extends StatefulWidget {
  const OrganizerEventDetailScreen({
    super.key,
    required this.eventId,
    this.extraTabs = const <OrganizerEventExtraTab>[],
    this.provider,
    this.repository,
    this.ownerId,
    this.onRequestReports,
    this.qrDownloader,
  });

  final String eventId;
  final List<OrganizerEventExtraTab> extraTabs;

  /// Provider yang sudah dimuat; bila null layar memuat sendiri dari repository.
  final EventProvider? provider;

  /// Repository kustom (dipakai test).
  final OrganizerEventRepository? repository;

  /// Owner aktif; demo fixture digunakan hanya pada mode demo.
  final String? ownerId;

  /// Callback opsional menuju tab Laporan milik Developer 2.
  final VoidCallback? onRequestReports;

  /// Pengunduh gambar QR opsional (dipakai pengujian).
  final Future<String?> Function({
    required String data,
    required String fileName,
  })?
  qrDownloader;

  @override
  State<OrganizerEventDetailScreen> createState() =>
      _OrganizerEventDetailScreenState();
}

class _OrganizerEventDetailScreenState
    extends State<OrganizerEventDetailScreen> {
  late final EventProvider _provider;
  late final bool _ownsProvider;
  bool _isDownloadingQr = false;

  @override
  void initState() {
    super.initState();
    _ownsProvider = widget.provider == null;
    final userId = AppConfig.mockMode
        ? OrganizerEventFixtures.demoOwnerId
        : context.read<AuthProvider>().user?.id ?? '';
    _provider =
        widget.provider ??
        EventProvider(
          repository: widget.repository ?? createOrganizerEventRepository(),
          ownerId: widget.ownerId ?? userId,
        );
    // Selalu muat detail agar layar dapat dibuka langsung tanpa data awal.
    _provider.loadEvent(widget.eventId);
  }

  @override
  void dispose() {
    if (_ownsProvider) _provider.dispose();
    super.dispose();
  }

  /// Tautan pendaftaran peserta yang dapat dibuka di browser.
  ///
  /// `public_url` dari server dipakai sebagai fallback, tetapi origin aplikasi
  /// yang sedang berjalan lebih diutamakan supaya tautan/QR tidak menunjuk ke
  /// host backend. Null berarti event belum tayang.
  String? _registrationShareUrl(EventModel event) {
    if (!event.hasPublicLink) return null;
    return AppConfig.publicRegistrationUrl(
      event.id,
      serverPublicUrl: event.publicUrl,
    );
  }

  Future<void> _copyLink(EventModel event) async {
    final url = _registrationShareUrl(event);
    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tautan publik belum tersedia. Terbitkan event terlebih dahulu.',
          ),
        ),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tautan pendaftaran peserta disalin.')),
    );
  }

  Future<void> _downloadQr(EventModel event) async {
    if (_isDownloadingQr) return;
    final url = _registrationShareUrl(event);
    if (url == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('QR belum tersedia. Terbitkan event terlebih dahulu.'),
        ),
      );
      return;
    }

    setState(() => _isDownloadingQr = true);
    try {
      final fileName = QrImageExporter.buildFileName(event.title);
      final downloader = widget.qrDownloader ?? QrImageExporter.downloadQrPng;
      final savedLocation = await downloader(data: url, fileName: fileName);
      if (!mounted) return;
      if (savedLocation != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('QR pendaftaran diunduh ($fileName).')),
        );
      } else {
        await Clipboard.setData(ClipboardData(text: url));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Perangkat tidak mendukung simpan berkas; tautan disalin.',
            ),
          ),
        );
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengunduh QR: $error'),
          backgroundColor: AppTheme.softRedBg,
        ),
      );
    } finally {
      if (mounted) setState(() => _isDownloadingQr = false);
    }
  }

  /// Terbitkan event melalui validasi server (D1-2).
  ///
  /// Hasil validasi ditampilkan apa adanya: bila gagal, event tetap DRAFT dan
  /// alasan dari server ditampilkan pada snackbar + kotak catatan validasi.
  Future<void> _publishEvent(EventModel event) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Terbitkan event?'),
        content: const Text(
          'Sistem akan memvalidasi kelengkapan event dan kategori tiket. Bila '
          'lolos, event langsung tayang dan tautan publik aktif tanpa approval '
          'Admin. Bila gagal, event tetap draft beserta daftar alasan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('publish-confirm-button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Terbitkan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final updated = await _provider.submitForReview(event.id);
    if (!mounted) return;
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _provider.actionError ?? 'Event belum memenuhi syarat publikasi.',
          ),
          backgroundColor: AppTheme.softRedBg,
          duration: const Duration(seconds: 8),
        ),
      );
      await _provider.loadEvent(widget.eventId);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated.isPublishedLike
              ? 'Event tayang. Tautan pendaftaran publik sudah aktif.'
              : 'Event belum memenuhi syarat publikasi.',
        ),
      ),
    );
    await _provider.loadEvent(widget.eventId);
  }

  Future<void> _openPreview(EventModel event) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrganizerEventPreviewScreen(event: event),
      ),
    );
  }

  Future<void> _openForm(EventModel event) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EventFormScreen(
          eventId: event.id,
          repository: _provider.repository,
        ),
      ),
    );
    if (saved == true && mounted) {
      await _provider.loadEvent(widget.eventId);
    }
  }

  Future<void> _submitForReview(
    EventModel event, {
    required bool resubmit,
  }) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(resubmit ? 'Ajukan ulang moderasi?' : 'Ajukan moderasi?'),
        content: Text(
          resubmit
              ? 'Event akan dikirim ulang ke moderator beserta perbaikan Anda.'
              : 'Event akan dikirim ke moderator. Status berubah menjadi '
                    '"Menunggu moderasi" dan tidak dapat diubah sampai ada '
                    'keputusan (simulasi).',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ajukan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final updated = await _provider.submitForReview(
      event.id,
      resubmit: resubmit,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated == null
              ? (_provider.actionError ?? 'Pengajuan gagal.')
              : 'Event diajukan. Status: ${updated.statusLabel} (simulasi).',
        ),
      ),
    );
    if (updated != null) await _provider.loadEvent(widget.eventId);
  }

  Future<void> _simulateModeration(EventModel event) async {
    final decision = await showAppDialog<OrganizerModerationDecision>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Simulasi keputusan moderator'),
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              'Panel ini hanya untuk memperagakan alur moderasi pada prototipe. '
              'Bukan aksi Owner dan tidak mewakili Admin sungguhan.',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: Colors.black54,
              ),
            ),
          ),
          for (final option in OrganizerModerationDecision.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(option),
              child: Text(option.label),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    if (decision == null) return;

    final updated = await _provider.simulateModeration(event.id, decision);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated == null
              ? (_provider.actionError ?? 'Simulasi gagal.')
              : 'Simulasi moderator: ${updated.statusLabel}.',
        ),
      ),
    );
    if (updated != null) await _provider.loadEvent(widget.eventId);
  }

  Future<void> _deleteEvent(EventModel event) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus draft event?'),
        content: Text(
          '"${event.title}" beserta kategori tiketnya akan dihapus dari '
          'Tindakan ini tidak dapat dibatalkan.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final deleted = await _provider.deleteEvent(event.id);
    if (!mounted) return;
    if (deleted) {
      Navigator.of(context).pop(true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_provider.actionError ?? 'Gagal menghapus draft.'),
      ),
    );
  }

  Future<void> _openTicketForm(
    EventModel event, {
    TicketTypeModel? existing,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => OrganizerTicketTypeFormScreen(
          provider: _provider,
          eventId: event.id,
          initial: existing,
          existingTypes: _provider.ticketTypes,
        ),
      ),
    );
    if (saved == true && mounted) {
      await _provider.loadEvent(event.id);
    }
  }

  Future<void> _toggleTicketType(EventModel event, TicketTypeModel type) async {
    final ok = await _provider.setTicketTypeActive(
      eventId: event.id,
      ticketTypeId: type.id,
      isActive: !type.isActive,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Kategori "${type.name}" '
                    '${type.isActive ? 'dinonaktifkan' : 'diaktifkan'}.'
              : (_provider.actionError ?? 'Gagal mengubah status kategori.'),
        ),
      ),
    );
  }

  Future<void> _deleteTicketType(EventModel event, TicketTypeModel type) async {
    if (type.hasTransactions) {
      await showAppDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Kategori tidak dapat dihapus'),
          content: Text(
            'Kategori "${type.name}" sudah memiliki ${type.sold} tiket terjual '
            'dan ${type.held} kuota tertahan. Riwayat transaksi harus '
            'dipertahankan, jadi kategori hanya dapat dinonaktifkan.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
      return;
    }

    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus kategori tiket?'),
        content: Text('"${type.name}" akan dihapus dari event ini.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final ok = await _provider.deleteTicketType(
      eventId: event.id,
      ticketTypeId: type.id,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Kategori "${type.name}" dihapus.'
              : (_provider.actionError ?? 'Gagal menghapus kategori.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _provider,
    builder: (context, _) {
      final event = _provider.selectedEvent;
      final extraTabs = widget.extraTabs;
      final tabs = <OrganizerEventExtraTab>[
        OrganizerEventExtraTab(
          label: 'Ringkasan',
          builder: (_) => _buildRingkasan(event!),
        ),
        OrganizerEventExtraTab(
          label: 'Informasi',
          builder: (_) => _buildInformasi(event!),
        ),
        OrganizerEventExtraTab(
          label: 'Tiket',
          builder: (_) => _buildTiket(event!),
        ),
        ...extraTabs,
      ];

      return DefaultTabController(
        length: tabs.length,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              event?.title ?? 'Detail Event',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: <Widget>[
              if (event != null) ...<Widget>[
                IconButton(
                  tooltip: 'Pratinjau publik',
                  onPressed: () => _openPreview(event),
                  icon: const Icon(Icons.visibility_outlined),
                ),
                IconButton(
                  tooltip: 'Salin tautan registrasi',
                  onPressed: () => _copyLink(event),
                  icon: const Icon(Icons.link),
                ),
                if (event.canBeEdited)
                  IconButton(
                    tooltip: 'Edit event',
                    onPressed: () => _openForm(event),
                    icon: const Icon(Icons.edit_outlined),
                  ),
              ],
            ],
            bottom: event == null
                ? null
                : TabBar(
                    isScrollable: true,
                    tabs: <Widget>[
                      for (final tab in tabs) Tab(text: tab.label),
                    ],
                  ),
          ),
          body: _buildBody(event, tabs),
        ),
      );
    },
  );

  Widget _buildBody(EventModel? event, List<OrganizerEventExtraTab> tabs) {
    if (_provider.hasAccessDenied) {
      return OrganizerAccessDeniedView(
        onBack: () => Navigator.of(context).maybePop(),
      );
    }
    if (_provider.hasError) {
      return OrganizerErrorView(
        message: _provider.loadError ?? 'Terjadi kesalahan.',
        onRetry: () => _provider.loadEvent(widget.eventId),
      );
    }
    if (_provider.isLoading || event == null) {
      return const OrganizerLoadingView(message: 'Memuat detail event...');
    }
    return TabBarView(
      children: <Widget>[for (final tab in tabs) tab.builder(context)],
    );
  }

  Widget _sectionCard(String title, Widget child, {Widget? trailing}) {
    return Card(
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
                    title,
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: Colors.black45),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: Colors.black45,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                (value == null || value.trim().isEmpty) ? '-' : value,
                style: const TextStyle(fontSize: AppTheme.fontSizeBody),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildRingkasan(EventModel event) {
    final summary = _provider.summary;
    final shareUrl = _registrationShareUrl(event);
    final period =
        '${core.DateUtils.formatDateTime(event.startDateTime)} - '
        '${core.DateUtils.formatDateTime(event.endDateTime)} '
        '(${OrganizerTimeZones.label(event.timeZone)})';

    return RefreshIndicator(
      onRefresh: () => _provider.loadEvent(event.id),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          // `Wrap` + `spaceBetween`: chip status di kiri, aksi di kanan, dan
          // otomatis turun baris bila ruang tidak cukup (layar sempit atau ukuran
          // teks diperbesar) sehingga tidak terjadi overflow.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OrganizerEventStatusChip(status: event.status),
              if (AppConfig.mockMode) ...<Widget>[
                if (event.canSubmitForReview)
                  FilledButton.tonalIcon(
                    key: const Key('summary-submit-button'),
                    onPressed: () => _submitForReview(event, resubmit: false),
                    icon: const Icon(Icons.send_outlined, size: 18),
                    label: const Text('Ajukan moderasi'),
                  )
                else if (event.canResubmit)
                  FilledButton.tonalIcon(
                    key: const Key('summary-resubmit-button'),
                    onPressed: () => _submitForReview(event, resubmit: true),
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Ajukan ulang'),
                  )
                else if (event.isPendingReview)
                  OutlinedButton.icon(
                    key: const Key('summary-simulate-button'),
                    onPressed: () => _simulateModeration(event),
                    icon: const Icon(Icons.gavel_outlined, size: 18),
                    label: const Text('Simulasi moderator'),
                  ),
              ] else if (!event.isPublishedLike)
                FilledButton.icon(
                  key: const Key('summary-publish-button'),
                  onPressed: () => _publishEvent(event),
                  icon: const Icon(Icons.publish_outlined, size: 18),
                  label: const Text('Terbitkan event'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          OrganizerStatGrid(
            tiles: <Widget>[
              OrganizerStatTile(
                label: 'Tiket terjual',
                value: OrganizerFormatters.thousands(summary?.ticketsSold ?? 0),
                icon: Icons.confirmation_number_outlined,
              ),
              OrganizerStatTile(
                label: 'Pesanan pending',
                value: OrganizerFormatters.thousands(
                  summary?.pendingOrders ?? 0,
                ),
                icon: Icons.hourglass_empty,
                color: AppTheme.warningColor,
              ),
              OrganizerStatTile(
                label: 'Peserta terdaftar',
                value: OrganizerFormatters.thousands(
                  summary?.participants ?? 0,
                ),
                icon: Icons.people_outline,
                color: AppTheme.secondaryColor,
              ),
              OrganizerStatTile(
                label: 'Check-in berhasil',
                value: OrganizerFormatters.thousands(summary?.checkedIn ?? 0),
                icon: Icons.how_to_reg_outlined,
                color: AppTheme.successColor,
              ),
              OrganizerStatTile(
                label: 'Sisa kuota',
                value: OrganizerFormatters.thousands(
                  summary?.ticketsRemaining ?? 0,
                ),
                icon: Icons.inventory_2_outlined,
                color: Colors.blueGrey,
              ),
              OrganizerStatTile(
                label: 'Penjualan kotor',
                value: OrganizerFormatters.rupiah(summary?.grossSales ?? 0),
                icon: Icons.payments_outlined,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _sectionCard(
            'Jadwal',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _infoRow(Icons.schedule, 'Waktu pelaksanaan', period),
                _infoRow(
                  Icons.public,
                  'Zona waktu',
                  OrganizerTimeZones.label(event.timeZone),
                ),
              ],
            ),
          ),
          _sectionCard(
            'Lokasi dan format',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _infoRow(Icons.category_outlined, 'Format', event.formatLabel),
                if (event.needsPhysicalLocation)
                  _infoRow(Icons.place_outlined, 'Alamat', event.location),
                if (event.needsOnlineUrl)
                  _infoRow(
                    Icons.videocam_outlined,
                    'Tautan online',
                    event.onlineUrl,
                  ),
                _infoRow(Icons.contacts_outlined, 'Kontak', event.contactInfo),
              ],
            ),
          ),
          _sectionCard(
            'Grafik penjualan',
            OrganizerMiniBarChart(series: _provider.salesPointSeries),
            trailing: const Text(
              '7 hari terakhir',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.slateGray,
              ),
            ),
          ),
          _sectionCard(
            'Tautan Pendaftaran Peserta',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    RegistrationQrView(
                      data: shareUrl,
                      size: 96,
                      onTap: shareUrl == null ? null : () => _downloadQr(event),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.subtleGray),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              shareUrl == null
                                  ? 'Belum aktif'
                                  : 'Tautan publik aktif',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeCaption,
                                fontWeight: FontWeight.w600,
                                color: shareUrl == null
                                    ? AppTheme.slateGray
                                    : AppTheme.successColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              shareUrl ?? 'Terbitkan event untuk mengaktifkan.',
                              key: const Key('event-public-link-text'),
                              maxLines: 2,
                              style: const TextStyle(
                                fontSize: AppTheme.fontSizeCaption,
                                color: AppTheme.offBlack,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    OutlinedButton.icon(
                      key: const Key('event-public-link-copy'),
                      onPressed: event.hasPublicLink
                          ? () => _copyLink(event)
                          : null,
                      icon: const Icon(Icons.copy, size: 17),
                      label: const Text('Salin tautan'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('event-public-qr-download'),
                      onPressed: event.hasPublicLink && !_isDownloadingQr
                          ? () => _downloadQr(event)
                          : null,
                      icon: _isDownloadingQr
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_outlined, size: 17),
                      label: Text(
                        _isDownloadingQr ? 'Mengunduh...' : 'Download QR',
                      ),
                    ),
                    if (widget.onRequestReports != null)
                      OutlinedButton.icon(
                        onPressed: widget.onRequestReports,
                        icon: const Icon(Icons.assessment_outlined, size: 17),
                        label: const Text('Laporan'),
                      ),
                  ],
                ),
              ],
            ),
          ),
          OrganizerStaffSection(eventId: event.id, eventTitle: event.title),
          // Peserta yang berhasil mendaftar — tepat di bawah Manajemen Staf.
          OrganizerRegisteredAttendeesSection(eventId: event.id),
          if (event.canBeDeleted || event.isPublishedLike)
            _sectionCard(
              'Tindakan lanjutan',
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (event.canBeDeleted)
                    TextButton.icon(
                      onPressed: () => _deleteEvent(event),
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.errorColor,
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Hapus draft event'),
                    ),
                  if (event.isPublishedLike)
                    const Text(
                      'Event yang sudah tayang tidak dapat dihapus.',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: AppTheme.slateGray,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReviewNoteBox(EventModel event) {
    final reasons = event.resolvedValidationErrors;
    final note = event.reviewNote?.trim();
    if (reasons.isEmpty && (note == null || note.isEmpty)) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.feedback_outlined,
                size: 18,
                color: Colors.orange,
              ),
              const SizedBox(width: 8),
              Text(
                'Catatan validasi / revisi',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (reasons.isNotEmpty) ...<Widget>[
            const Text(
              'Event belum dapat tayang karena:',
              style: TextStyle(
                fontSize: AppTheme.fontSizeLabel,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            for (final reason in reasons)
              Padding(
                key: Key('validation-error-$reason'),
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      '• ',
                      style: TextStyle(fontSize: AppTheme.fontSizeLabel),
                    ),
                    Expanded(
                      child: Text(
                        reason,
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeLabel,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ] else
            Text(
              note!,
              style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
            ),
          const SizedBox(height: 8),
          Text(
            AppConfig.mockMode
                ? 'Catatan ini berasal dari fixture demo dan tidak dapat diubah '
                      'oleh Owner.'
                : 'Catatan ini berasal dari validasi server saat publikasi atau '
                      'dari moderator. Perbaiki data lalu terbitkan ulang.',
            style: const TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInformasi(EventModel event) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _buildReviewNoteBox(event),
        _sectionCard(
          'Informasi dasar',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _infoRow(Icons.title, 'Nama event', event.title),
              _infoRow(Icons.label_outline, 'Kategori', event.category),
              _infoRow(
                Icons.description_outlined,
                'Deskripsi',
                event.description,
              ),
              _infoRow(Icons.image_outlined, 'Poster', event.posterUrl),
              _infoRow(
                Icons.storefront_outlined,
                'Penyelenggara',
                event.organizerName,
              ),
              _infoRow(Icons.contacts_outlined, 'Kontak', event.contactInfo),
            ],
          ),
        ),
        _sectionCard(
          'Jadwal',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _infoRow(
                Icons.play_circle_outline,
                'Mulai',
                core.DateUtils.formatDateTime(event.startDateTime),
              ),
              _infoRow(
                Icons.stop_circle_outlined,
                'Selesai',
                core.DateUtils.formatDateTime(event.endDateTime),
              ),
              _infoRow(
                Icons.public,
                'Zona waktu',
                OrganizerTimeZones.label(event.timeZone),
              ),
            ],
          ),
        ),
        _sectionCard(
          'Lokasi dan format',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _infoRow(Icons.category_outlined, 'Format', event.formatLabel),
              _infoRow(Icons.place_outlined, 'Alamat', event.location),
              _infoRow(
                Icons.videocam_outlined,
                'Tautan online',
                event.onlineUrl,
              ),
            ],
          ),
        ),
        _sectionCard(
          'Pengaturan registrasi',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Data peserta yang wajib diisi',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: Colors.black45,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final field in event.attendeeFields)
                    Chip(
                      label: Text(
                        OrganizerAttendeeFields.label(field),
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                        ),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _infoRow(
                Icons.info_outline,
                'Informasi publik',
                event.publicInfo,
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        if (event.canBeEdited)
          FilledButton.icon(
            key: const Key('info-edit-button'),
            onPressed: () => _openForm(event),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit informasi event'),
          )
        else
          OrganizerInfoBanner(
            message:
                'Event berstatus ${event.statusLabel} tidak dapat diubah. '
                'Tunggu keputusan moderator atau hubungi admin.',
            color: AppTheme.warningColor,
            icon: Icons.lock_clock,
          ),
      ],
    );
  }

  Widget _buildTicketChip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: AppTheme.fontSizeCaption,
        color: Colors.black54,
      ),
    ),
  );

  Widget _buildTicketTile(EventModel event, TicketTypeModel type) {
    final period = type.salesStart == null && type.salesEnd == null
        ? 'Tanpa batas periode'
        : '${core.DateUtils.formatDate(type.salesStart)} - '
              '${core.DateUtils.formatDate(type.salesEnd)}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        type.name,
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeBodyLarge,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (type.description != null)
                        Text(
                          type.description!,
                          style: const TextStyle(
                            fontSize: AppTheme.fontSizeCaption,
                            color: Colors.black54,
                          ),
                        ),
                    ],
                  ),
                ),
                Switch(
                  value: type.isActive,
                  onChanged: event.canBeEdited
                      ? (_) => _toggleTicketType(event, type)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              OrganizerFormatters.rupiah(type.price),
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                _buildTicketChip('Kuota ${type.quota}'),
                _buildTicketChip('Terjual ${type.sold}'),
                _buildTicketChip('Tertahan ${type.held}'),
                _buildTicketChip('Sisa ${type.remainingQuota}'),
                _buildTicketChip(
                  type.maxPerOrder == null
                      ? 'Batas platform'
                      : 'Maks ${type.maxPerOrder}/order',
                ),
                _buildTicketChip(period),
                _buildTicketChip(type.isActive ? 'Aktif' : 'Nonaktif'),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                TextButton.icon(
                  onPressed: () => _openTicketForm(event, existing: type),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Ubah'),
                ),
                TextButton.icon(
                  onPressed: () => _deleteTicketType(event, type),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                  ),
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Hapus'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTiket(EventModel event) {
    final types = _provider.ticketTypes;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Kategori tiket (${types.length})',
                style: Theme.of(context).textTheme.titleSmall
                   ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton.tonalIcon(
              key: const Key('ticket-add-button'),
              onPressed: event.canBeEdited
                  ? () => _openTicketForm(event)
                  : null,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (types.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  const Icon(
                    Icons.confirmation_number_outlined,
                    size: 48,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Belum ada kategori tiket',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tambahkan minimal satu kategori agar peserta dapat memesan '
                    'tiket.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: event.canBeEdited
                        ? () => _openTicketForm(event)
                        : null,
                    child: const Text('Tambah kategori tiket'),
                  ),
                ],
              ),
            ),
          )
        else
          for (final type in types) _buildTicketTile(event, type),
        const SizedBox(height: 16),
        // Desain tiket (PRD §5) dibuka lewat layar khusus agar data desain hanya
        // dimuat saat dibutuhkan dan susunan tab Tiket tetap seperti semula.
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Desain tiket',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeBodyLarge,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Unggah desain sendiri atau pakai template, lalu atur posisi QR. '
                  'Desain dipakai saat tiket peserta diterbitkan.',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  key: const Key('ticket-design-open'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TicketDesignScreen(
                        eventId: event.id,
                        eventTitle: event.title,
                        ticketTypes: types,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.brush_outlined, size: 18),
                  label: const Text('Atur desain tiket'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
