import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as core;
import '../../../core/widgets/responsive_layout.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../models/event/event_model.dart';
import '../../../models/event/ticket_type_model.dart';
import '../../../routes/app_routes.dart';
import '../../../services/public_event/public_event_service.dart';
import '../../organizer/events/widgets/organizer_summary_widgets.dart';

/// Landing publik event — dibuka guest tanpa login lewat tautan
/// `/e/{eventId}` (PRD §6.1, §7; D1-4).
///
/// Halaman ini adalah **halaman awal pendaftaran**: banner acara, informasi
/// pelaksanaan, kategori tiket, dan kontak panitia ditampilkan sebelum peserta
/// menekan `Daftar Sekarang`. Tombol tersebut tetap membuka
/// [PublicRegistrationScreen] lewat route dan parameter yang sama, sehingga
/// formulir, validasi, serta alur pesanan tidak berubah.
class PublicEventScreen extends StatefulWidget {
  const PublicEventScreen({super.key, required this.eventId, this.service});

  final String eventId;

  /// Dapat diganti pada test untuk menguji seluruh state tanpa HTTP.
  final PublicEventService? service;

  @override
  State<PublicEventScreen> createState() => _PublicEventScreenState();
}

enum _PublicEventStatus { loading, ready, unavailable, error }

class _PublicEventScreenState extends State<PublicEventScreen> {
  late final PublicEventService _service =
      widget.service ?? PublicEventService();

  _PublicEventStatus _status = _PublicEventStatus.loading;
  PublicEventData? _data;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = _PublicEventStatus.loading;
      _message = null;
    });
    try {
      final data = await _service.loadEvent(widget.eventId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _status = _PublicEventStatus.ready;
      });
    } on PublicEventUnavailableException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.message;
        _status = _PublicEventStatus.unavailable;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.toString();
        _status = _PublicEventStatus.error;
      });
    }
  }

  void _openRegistration(EventModel event) {
    Navigator.of(context)
        .pushNamed(AppRoutes.publicEventRegisterPath(event.id));
  }

  String _priceLabel(double value) =>
      value <= 0 ? 'Gratis' : OrganizerFormatters.rupiah(value);

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Membuka tautan eksternal untuk kontak panitia (email/WhatsApp/telepon).
  ///
  /// Hanya dipakai oleh kartu kontak; alur pendaftaran tidak tersentuh.
  /// Kegagalan membuka tautan cukup diberitahukan lewat SnackBar.
  Future<void> _openExternal(Uri uri, String label) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) _showMessage('Tautan $label tidak dapat dibuka.');
    } catch (_) {
      _showMessage('Tautan $label tidak dapat dibuka.');
    }
  }

  /// Label jam `HH:mm` pada waktu lokal perangkat.
  String _timeLabel(DateTime value) {
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  /// Tanggal dan rentang waktu pelaksanaan dalam satu nilai ringkas.
  String _scheduleLabel(EventModel event) {
    final start = event.startDateTime.toLocal();
    final end = event.endDateTime.toLocal();
    final sameDay =
        start.year == end.year &&
        start.month == end.month &&
        start.day == end.day;
    final date = sameDay
        ? core.DateUtils.formatDate(start)
        : '${core.DateUtils.formatDate(start)} - '
              '${core.DateUtils.formatDate(end)}';
    return '$date\n${_timeLabel(start)} - ${_timeLabel(end)}';
  }

  bool _isOnline(EventModel event) =>
      event.eventType.trim().toLowerCase() == 'online';

  IconData _locationIcon(EventModel event) {
    switch (event.eventType.trim().toLowerCase()) {
      case 'online':
        return Icons.videocam_outlined;
      case 'hybrid':
        return Icons.cell_tower;
      default:
        return Icons.location_on_outlined;
    }
  }

  String _locationTitle(EventModel event) =>
      _isOnline(event) ? 'Acara online' : 'Lokasi acara';

  /// Lokasi fisik atau keterangan acara daring — tidak mengarang alamat.
  String _locationValue(EventModel event) {
    final location = event.location?.trim() ?? '';
    final onlineUrl = event.onlineUrl?.trim() ?? '';
    if (_isOnline(event)) {
      return onlineUrl.isEmpty
          ? 'Diselenggarakan secara online'
          : 'Online\n$onlineUrl';
    }
    if (location.isNotEmpty) {
      return onlineUrl.isEmpty ? location : '$location\nJuga tersedia online';
    }
    if (onlineUrl.isNotEmpty) return onlineUrl;
    return 'Akan diumumkan oleh penyelenggara';
  }

  /// Label format pelaksanaan yang tampil sebagai chip.
  String _formatLabel(EventModel event) {
    switch (event.eventType.trim().toLowerCase()) {
      case 'online':
        return 'ONLINE';
      case 'hybrid':
        return 'HYBRID';
      default:
        return 'OFFLINE';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Event')),
      body: _buildBody(),
      bottomNavigationBar: _status == _PublicEventStatus.ready
          ? _buildBottomBar()
          : null,
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case _PublicEventStatus.loading:
        return _PublicEventSkeleton(
          key: const Key('public-event-loading'),
        );
      case _PublicEventStatus.unavailable:
        return _buildMessageState(
          key: const Key('public-event-unavailable'),
          icon: Icons.event_busy_outlined,
          title: 'Event tidak tersedia',
          message:
              _message ??
              'Event belum dipublikasikan atau sudah tidak tersedia.',
        );
      case _PublicEventStatus.error:
        return _buildMessageState(
          key: const Key('public-event-error'),
          icon: Icons.cloud_off_outlined,
          title: 'Gagal memuat event',
          message: _message ?? 'Periksa koneksi lalu coba lagi.',
          color: AppTheme.errorColor,
        );
      case _PublicEventStatus.ready:
        return _buildContent(_data!);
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

  Widget _buildContent(PublicEventData data) {
    final event = data.event;
    final now = DateTime.now();
    final sellable = data.sellableTypes(now);
    final contact = _OrganizerContact.parse(event.contactInfo);

    return ResponsivePage(
      child: ListView(
        key: const Key('public-event-content'),
        padding: ResponsiveLayout.pagePadding(context, bottom: 28),
        children: <Widget>[
          _buildHero(event),
          const SizedBox(height: 18),
          _buildTitleBlock(event),
          const SizedBox(height: 16),
          _buildFacts(event),
          const SizedBox(height: 16),
          _buildAboutCard(event),
          const SizedBox(height: 22),
          _buildTicketSection(data, now, sellable),
          if (contact != null && !contact.isEmpty) ...<Widget>[
            const SizedBox(height: 22),
            _buildContactCard(event, contact),
          ],
        ],
      ),
    );
  }

  /// Banner event memakai `poster_url` — gambar yang sama dengan kartu event
  /// pada dashboard Organizer.
  ///
  /// Poster ditampilkan utuh (`BoxFit.contain`) di atas salinan poster yang
  /// diburamkan sebagai latar, sehingga rasio asli terjaga dan tidak ada bagian
  /// penting yang terpotong. Event tanpa poster memakai gradasi identitas.
  Widget _buildHero(EventModel event) {
    final poster = event.posterUrl?.trim() ?? '';
    final compact = ResponsiveLayout.isCompact(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: compact ? 16 / 10 : 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (poster.isEmpty)
              _buildHeroFallback()
            else ...<Widget>[
              // Latar gelap selama gambar dimuat agar banner tidak kosong.
              ColoredBox(color: AppTheme.scrim),
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Image.network(
                  poster,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      ColoredBox(color: AppTheme.scrim),
                ),
              ),
              ColoredBox(color: AppTheme.scrim.withValues(alpha: 0.42)),
              Image.network(
                poster,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => _buildHeroFallback(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeroFallback() => DecoratedBox(
    key: const Key('public-event-hero-fallback'),
    decoration: BoxDecoration(gradient: AppTheme.brandGradient),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.confirmation_number_outlined,
            size: 54,
            color: Colors.white.withValues(alpha: 0.9),
          ),
          const SizedBox(height: 10),
          Text(
            'E-Ticket Event',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: AppTheme.fontSizeLabel,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    ),
  );

  /// Kategori, format pelaksanaan, judul, dan penyelenggara.
  Widget _buildTitleBlock(EventModel event) {
    final category = event.category?.trim() ?? '';
    final organizer = event.organizerName?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            if (category.isNotEmpty) _badge(category, AppTheme.primaryColor),
            _badge(
              _formatLabel(event),
              AppTheme.offBlack,
              background: AppTheme.warmLightGray,
              icon: _locationIcon(event),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          event.title,
          style: const TextStyle(
            fontSize: AppTheme.fontSizeMetric,
            fontWeight: FontWeight.w700,
            height: 1.25,
            letterSpacing: -0.3,
          ),
        ),
        if (organizer.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Icon(
                Icons.account_circle_outlined,
                size: 16,
                color: AppTheme.slateGray,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Diselenggarakan oleh $organizer',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeLabel,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.slateGray,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Jadwal dan lokasi: berdampingan pada layar lebar, bertumpuk di ponsel.
  Widget _buildFacts(EventModel event) {
    final schedule = _factCard(
      icon: Icons.calendar_month_outlined,
      label: 'Tanggal & waktu',
      value: _scheduleLabel(event),
    );
    final location = _factCard(
      icon: _locationIcon(event),
      label: _locationTitle(event),
      value: _locationValue(event),
    );
    if (ResponsiveLayout.isCompact(context)) {
      return Column(
        children: <Widget>[schedule, const SizedBox(height: 10), location],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: schedule),
          const SizedBox(width: 12),
          Expanded(child: location),
        ],
      ),
    );
  }

  Widget _factCard({
    required IconData icon,
    required String label,
    required String value,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppTheme.pureWhite,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppTheme.subtleGray),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppTheme.softTerracottaBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppTheme.primaryColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                  color: AppTheme.slateGray,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeBody,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: AppTheme.offBlack,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _badge(
    String label,
    Color color, {
    Color? background,
    IconData? icon,
  }) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: icon == null ? 10 : 9,
      vertical: 4,
    ),
    decoration: BoxDecoration(
      color: background ?? color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
        ],
        Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w500,
            fontSize: AppTheme.fontSizeCaption,
          ),
        ),
      ],
    ),
  );

  /// Deskripsi acara dan informasi tambahan dari penyelenggara.
  Widget _buildAboutCard(EventModel event) {
    final description = event.description?.trim() ?? '';
    final publicInfo = event.publicInfo?.trim() ?? '';
    final hasDescription = description.isNotEmpty;
    final hasPublicInfo = publicInfo.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.subtleGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.info_outline, size: 18, color: AppTheme.primaryColor),
              SizedBox(width: 8),
              Text(
                'Tentang acara',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeBodyLarge,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            hasDescription
                ? description
                : 'Penyelenggara belum menambahkan deskripsi untuk acara ini.',
            style: TextStyle(
              fontSize: AppTheme.fontSizeBody,
              height: 1.65,
              color: hasDescription ? AppTheme.offBlack : AppTheme.slateGray,
            ),
          ),
          if (hasPublicInfo) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.softTerracottaBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.campaign_outlined,
                    size: 16,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      publicInfo,
                      style: const TextStyle(
                        fontSize: AppTheme.fontSizeLabel,
                        height: 1.55,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Daftar kategori tiket yang tayang untuk calon peserta.
  Widget _buildTicketSection(
    PublicEventData data,
    DateTime now,
    List<TicketTypeModel> sellable,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Row(
        children: <Widget>[
          const Expanded(
            child: Text(
              'Kategori tiket',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCardHeading,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '${data.ticketTypes.length} kategori',
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              fontWeight: FontWeight.w600,
              color: AppTheme.slateGray,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (data.ticketTypes.isEmpty)
        Container(
          key: const Key('public-event-empty-tickets'),
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppTheme.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.subtleGray),
          ),
          child: Text(
            'Belum ada kategori tiket untuk acara ini.',
            style: TextStyle(color: AppTheme.slateGray),
          ),
        )
      else
        ...data.ticketTypes.map((type) => _ticketCard(type, now)),
      if (data.ticketTypes.isNotEmpty && sellable.isEmpty)
        Text(
          'Semua kategori sedang tidak dapat dipesan (habis atau di luar '
          'periode penjualan).',
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            color: AppTheme.errorColor,
          ),
        ),
    ],
  );

  /// Kontak panitia — hanya tampil bila `contact_info` event memuat email atau
  /// nomor telepon. Tidak ada kontak yang dibuat di sisi aplikasi.
  Widget _buildContactCard(EventModel event, _OrganizerContact contact) {
    final organizer = event.organizerName?.trim() ?? '';
    final subject = Uri.encodeComponent('Tanya acara ${event.title}');
    final chatText = Uri.encodeComponent(
      'Halo, saya ingin bertanya tentang ${event.title}.',
    );
    final rows = <Widget>[];
    for (var index = 0; index < contact.emails.length; index++) {
      final email = contact.emails[index];
      rows.add(
        _contactRow(
          key: Key('public-event-contact-email-$index'),
          icon: Icons.mail_outline,
          label: 'Email panitia',
          value: email,
          actionLabel: 'Kirim email',
          onTap: () => _openExternal(
            Uri(scheme: 'mailto', path: email, query: 'subject=$subject'),
            'email',
          ),
        ),
      );
    }
    for (var index = 0; index < contact.whatsAppNumbers.length; index++) {
      final number = contact.whatsAppNumbers[index];
      rows.add(
        _contactRow(
          key: Key('public-event-contact-whatsapp-$index'),
          icon: Icons.chat_bubble_outline,
          label: 'WhatsApp panitia',
          value: '+$number',
          actionLabel: 'Chat',
          onTap: () => _openExternal(
            Uri.parse('https://wa.me/$number?text=$chatText'),
            'WhatsApp',
          ),
        ),
      );
    }
    for (var index = 0; index < contact.phoneNumbers.length; index++) {
      final number = contact.phoneNumbers[index];
      rows.add(
        _contactRow(
          key: Key('public-event-contact-phone-$index'),
          icon: Icons.call_outlined,
          label: 'Telepon panitia',
          value: number,
          actionLabel: 'Telepon',
          onTap: () =>
              _openExternal(Uri(scheme: 'tel', path: number), 'telepon'),
        ),
      );
    }
    final note = contact.note;
    if (note != null && note.isNotEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            note,
            style: TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              height: 1.5,
              color: AppTheme.slateGray,
            ),
          ),
        ),
      );
    }

    return Container(
      key: const Key('public-event-contact-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.subtleGray),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.softGreenBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.support_agent,
                  size: 19,
                  color: AppTheme.successColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Kontak panitia',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeBodyLarge,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      organizer.isEmpty
                          ? 'Hubungi panitia bila butuh bantuan'
                          : 'Hubungi $organizer bila butuh bantuan',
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
          ...rows,
        ],
      ),
    );
  }

  Widget _contactRow({
    required Key key,
    required IconData icon,
    required String label,
    required String value,
    required String actionLabel,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.subtleGray),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 18, color: AppTheme.primaryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.slateGray,
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeLabel,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.offBlack,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                actionLabel,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.open_in_new,
                size: 14,
                color: AppTheme.primaryColor,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _ticketCard(TicketTypeModel type, DateTime now) {
    final available = type.isSellableAt(now);
    return Container(
      key: Key('public-ticket-${type.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: available ? AppTheme.pureWhite : AppTheme.neutralSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: available
              ? AppTheme.primaryColor.withValues(alpha: 0.3)
              : AppTheme.warmLightGray,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  type.name,
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeBodyLarge,
                    fontWeight: FontWeight.w600,
                    color: available ? AppTheme.offBlack : AppTheme.slateGray,
                  ),
                ),
                if (type.description != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    type.description!,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.slateGray,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  available
                      ? 'Sisa kuota: ${type.remainingQuota} tiket'
                      : 'Tidak tersedia untuk dipesan',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: available ? Colors.green.shade700 : Colors.red,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            _priceLabel(type.price),
            style: TextStyle(
              fontSize: AppTheme.fontSizeBodyLarge,
              fontWeight: FontWeight.w600,
              color: available ? AppTheme.primaryColor : AppTheme.neutral,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    final data = _data!;
    final sellable = data.sellableTypes(DateTime.now());
    final enabled = sellable.isNotEmpty;
    final cheapest = data.ticketTypes.isEmpty
        ? 0.0
        : data.ticketTypes
              .map((type) => type.price)
              .reduce((left, right) => left < right ? left : right);
    final buttonLabel = enabled ? 'Daftar Sekarang' : 'Tiket tidak tersedia';

    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontal = screenWidth < 380 ? 16.0 : 20.0;
    final contentWidth =
        (screenWidth < ResponsiveLayout.maxContentWidth
            ? screenWidth
            : ResponsiveLayout.maxContentWidth) -
        horizontal * 2;
    // Layar sangat sempit: tombol turun ke baris sendiri agar label dan harga
    // tidak saling menekan.
    final stackAction = contentWidth < 320;

    final priceColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Mulai dari',
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            fontWeight: FontWeight.w500,
            color: AppTheme.slateGray,
          ),
        ),
        Text(
          _priceLabel(cheapest),
          style: TextStyle(
            fontSize: AppTheme.fontSizeCardHeading,
            fontWeight: FontWeight.w600,
            color: AppTheme.primaryColor,
          ),
        ),
      ],
    );

    final action = ElevatedButton(
      key: const Key('public-event-register-button'),
      onPressed: enabled ? () => _openRegistration(data.event) : null,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        elevation: enabled ? 4 : 0,
        shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(
        buttonLabel,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: AppTheme.fontSizeButton,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    final content = stackAction
        ? Column(
            // `MainAxisSize.min` wajib: tanpa ini Column mengisi seluruh tinggi
            // yang tersedia dan membuat bar aksi setinggi layar.
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[priceColumn, const SizedBox(height: 10), action],
          )
        : Row(
            children: <Widget>[
              Expanded(child: priceColumn),
              const SizedBox(width: 16),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentWidth * 0.62),
                child: action,
              ),
            ],
          );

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
        // `ResponsivePage`/`LayoutBuilder` tidak dipakai di sini: keduanya
        // mengisi seluruh tinggi yang tersedia, sehingga bar aksi menjadi
        // setinggi layar dan body halaman (banner + informasi acara) menyusut
        // ke 0 dp — penyebab halaman hanya menampilkan tombol daftar.
        // `Align(heightFactor: 1)` membuat bar ini setinggi isinya saja.
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ResponsiveLayout.maxContentWidth,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontal,
                vertical: 12,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Kontak panitia yang dibaca dari `contact_info` event.
///
/// Nilai hanya diambil dari data event (email/telepon yang diisi Organizer);
/// tidak ada alamat atau nomor yang dibuat di sisi aplikasi. Teks yang bukan
/// email/nomor tetap ditampilkan sebagai catatan agar informasi penyelenggara
/// tidak hilang.
class _OrganizerContact {
  const _OrganizerContact({
    this.emails = const <String>[],
    this.whatsAppNumbers = const <String>[],
    this.phoneNumbers = const <String>[],
    this.note,
  });

  final List<String> emails;

  /// Nomor WhatsApp format internasional tanpa `+` (mis. `6281234567890`).
  final List<String> whatsAppNumbers;

  /// Nomor telepon siap pakai untuk tautan `tel:` (mis. `+62211234567`).
  final List<String> phoneNumbers;

  /// Teks kontak yang bukan email/nomor (mis. jam layanan panitia).
  final String? note;

  bool get isEmpty =>
      emails.isEmpty &&
      whatsAppNumbers.isEmpty &&
      phoneNumbers.isEmpty &&
      (note == null || note!.isEmpty);

  static final RegExp _emailPattern = RegExp(
    r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}',
  );

  /// Nomor Indonesia: `08xx`, `628xx`, atau `+628xx`.
  static final RegExp _phonePattern = RegExp(
    r'(?:\+?62|0)[0-9\-\s().]{6,16}[0-9]',
  );

  /// Membaca email dan nomor telepon dari teks kontak bebas.
  static _OrganizerContact? parse(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;

    final emails = <String>[];
    var withoutEmails = text;
    for (final match in _emailPattern.allMatches(text)) {
      final email = match.group(0)!;
      if (!emails.contains(email)) emails.add(email);
      withoutEmails = withoutEmails.replaceFirst(email, ' ');
    }

    final whatsAppNumbers = <String>[];
    final phoneNumbers = <String>[];
    var withoutPhones = withoutEmails;
    for (final match in _phonePattern.allMatches(withoutEmails)) {
      final rawNumber = match.group(0)!;
      final digits = rawNumber.replaceAll(RegExp(r'[^0-9]'), '');
      final international = digits.startsWith('62')
          ? digits
          : digits.startsWith('0')
          ? '62${digits.substring(1)}'
          : digits;
      // Nomor terlalu pendek/panjang bukan kontak yang bisa dihubungi.
      if (international.length < 9 || international.length > 15) continue;
      if (international.startsWith('628')) {
        if (!whatsAppNumbers.contains(international)) {
          whatsAppNumbers.add(international);
        }
      } else if (!phoneNumbers.contains('+$international')) {
        phoneNumbers.add('+$international');
      }
      withoutPhones = withoutPhones.replaceFirst(rawNumber, ' ');
    }

    final leftover = withoutPhones
        .replaceAll(RegExp(r'[|,;/•·]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // Sisa teks hanya ditampilkan bila benar-benar berisi keterangan; label
    // seperti "WA" atau "email" dibuang agar tidak menjadi baris tanpa makna.
    final normalized = leftover.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    const labels = <String>{
      'wa',
      'whatsapp',
      'email',
      'mail',
      'telp',
      'telepon',
      'phone',
      'hp',
      'kontak',
      'contact',
      'cp',
      'call',
      'chat',
    };
    final note =
        RegExp(r'[A-Za-z]').hasMatch(leftover) && !labels.contains(normalized)
        ? leftover
        : null;

    return _OrganizerContact(
      emails: emails,
      whatsAppNumbers: whatsAppNumbers,
      phoneNumbers: phoneNumbers,
      note: note,
    );
  }
}

/// Kerangka halaman event publik.
///
/// Meniru susunan konten asli: banner rasio 16:10 (ponsel) atau 16:9 (layar
/// lebar), judul, kartu fakta, kartu deskripsi, dan daftar tipe tiket. Padding
/// memakai [ResponsiveLayout.pagePadding] yang sama sehingga tepi halaman tidak
/// bergeser saat konten asli muncul.
class _PublicEventSkeleton extends StatelessWidget {
  const _PublicEventSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final compact = ResponsiveLayout.isCompact(context);
    return SkeletonBlock(
      label: 'Memuat informasi event',
      child: ResponsivePage(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: ResponsiveLayout.pagePadding(context, bottom: 28),
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: compact ? 16 / 10 : 16 / 9,
                child: const SkeletonBox(
                  width: double.infinity,
                  height: double.infinity,
                  radius: 0,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const SkeletonLine(height: 24, widthFactor: 0.86),
            const SizedBox(height: 10),
            const SkeletonLine(height: 24, widthFactor: 0.5),
            const SizedBox(height: 18),
            const _PublicEventFactsSkeleton(),
            const SizedBox(height: 16),
            const SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SkeletonLine(width: 128, height: 16),
                  SizedBox(height: 14),
                  SkeletonText(lines: 3, lastLineFactor: 0.5),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const SkeletonListCard(
              margin: EdgeInsets.only(bottom: 10),
              showAvatar: false,
            ),
            const SkeletonListCard(
              margin: EdgeInsets.only(bottom: 10),
              showAvatar: false,
            ),
          ],
        ),
      ),
    );
  }
}

/// Kerangka kartu fakta event (tanggal, lokasi, tipe pelaksanaan).
class _PublicEventFactsSkeleton extends StatelessWidget {
  const _PublicEventFactsSkeleton();

  @override
  Widget build(BuildContext context) => const SkeletonCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SkeletonLine(width: 112, height: 14),
        SizedBox(height: 16),
        SkeletonInfoRow(textWidth: 150),
        SizedBox(height: 12),
        SkeletonInfoRow(textWidth: 128),
        SizedBox(height: 12),
        SkeletonInfoRow(textWidth: 96),
      ],
    ),
  );
}

