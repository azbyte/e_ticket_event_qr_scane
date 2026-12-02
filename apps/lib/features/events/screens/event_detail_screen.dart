import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as app_date;
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../models/event/ticket_type_model.dart';
import '../../../providers/event_provider.dart';
import '../../registration/screens/registration_screen.dart';

/// Event detail screen displaying full event info and ticket options (PRD section 7.2 C).
class EventDetailScreen extends StatefulWidget {
  const EventDetailScreen({super.key, this.eventId});

  final String? eventId;

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  final EventProvider _provider = EventProvider.instance;
  late String _effectiveEventId;

  @override
  void initState() {
    super.initState();
    _effectiveEventId = widget.eventId ?? 'evt-001';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // If passed through route arguments, prioritize that
      final routeArg = ModalRoute.of(context)?.settings.arguments;
      if (routeArg is String && routeArg.isNotEmpty) {
        _effectiveEventId = routeArg;
      }
      _loadEvent();
    });
  }

  void _loadEvent() {
    _provider.loadEvent(_effectiveEventId);
  }

  String _formatCurrency(double amount) {
    if (amount <= 0) return 'Gratis';
    final str = amount.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $str';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) {
        final event = _provider.selectedEvent;
        final ticketTypes = _provider.ticketTypes;
        final loading = _provider.isLoading;
        final error = _provider.loadError ?? _provider.error;
        // Hanya event tayang dengan kategori yang dapat dipesan yang boleh
        // menampilkan alur pendaftaran (D1-4 K5).
        final canRegister =
            event != null &&
            event.isPublic &&
            (event.status == 'published' || event.status == 'approved') &&
            ticketTypes.any((type) => type.isSellableAt(DateTime.now()));

        return Scaffold(
          body: loading
              ? const _EventDetailSkeleton()
              : error != null || event == null
              ? Scaffold(
                  appBar: AppBar(title: const Text('Detail Event')),
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 56,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            error ?? 'Event tidak ditemukan.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _loadEvent,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : CustomScrollView(
                  slivers: [
                    // Sliver AppBar with Poster
                    SliverAppBar(
                      expandedHeight: 240,
                      pinned: true,
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.surfaceMuted,
                        child: IconButton(
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      flexibleSpace: FlexibleSpaceBar(
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (event.posterUrl != null &&
                                event.posterUrl!.isNotEmpty)
                              Image.network(
                                event.posterUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    _buildHeaderFallback(),
                              )
                            else
                              _buildHeaderFallback(),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Colors.transparent, AppTheme.scrim],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Event Main Content
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Category and Event Type Badges
                            Row(
                              children: [
                                if (event.category != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryColor.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      event.category!,
                                      style: TextStyle(
                                        color: AppTheme.primaryColor,
                                        fontWeight: FontWeight.w500,
                                        fontSize: AppTheme.fontSizeCaption,
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.warmLightGray,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    event.eventType.toUpperCase(),
                                    style: TextStyle(
                                      color: AppTheme.neutralDeep,
                                      fontWeight: FontWeight.w500,
                                      fontSize: AppTheme.fontSizeCaption,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Title
                            Text(
                              event.title,
                              style: const TextStyle(
                                fontSize: AppTheme.fontSizePageTitle,
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Date Card
                            _buildInfoTile(
                              icon: Icons.calendar_today,
                              iconColor: AppTheme.primaryColor,
                              title: 'Waktu Pelaksanaan',
                              subtitle:
                                  '${app_date.DateUtils.formatDateTime(event.startDateTime)} - ${app_date.DateUtils.formatDateTime(event.endDateTime)}',
                            ),
                            const SizedBox(height: 12),

                            // Location Card
                            _buildInfoTile(
                              icon: Icons.location_on,
                              iconColor: AppTheme.primaryDarkColor,
                              title: 'Lokasi / Platform',
                              subtitle:
                                  event.location ??
                                  (event.onlineUrl ??
                                      'Akan diumumkan oleh penyelenggara'),
                            ),
                            const SizedBox(height: 12),

                            // Contact Info
                            if (event.contactInfo != null &&
                                event.contactInfo!.isNotEmpty)
                              _buildInfoTile(
                                icon: Icons.contact_support_outlined,
                                iconColor: AppTheme.successColor,
                                title: 'Kontak Penyelenggara',
                                subtitle: event.contactInfo!,
                              ),

                            const Divider(height: 36),

                            // Description
                            const Text(
                              'Tentang Acara Ini',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeCardHeading,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              event.description ??
                                  'Belum ada deskripsi untuk acara ini.',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeBody,
                                height: 1.6,
                                color: AppTheme.neutralDeep,
                              ),
                            ),

                            const Divider(height: 36),

                            // Ticket Types Section
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Kategori Tiket',
                                  style: TextStyle(
                                    fontSize: AppTheme.fontSizeCardHeading,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${ticketTypes.length} Kategori',
                                  style: TextStyle(
                                    color: AppTheme.slateGray,
                                    fontSize: AppTheme.fontSizeLabel,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            if (ticketTypes.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: AppTheme.neutralSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    'Belum ada kategori tiket untuk acara ini.',
                                    style: TextStyle(color: AppTheme.neutral),
                                  ),
                                ),
                              )
                            else
                              ...ticketTypes.map(
                                (tt) => _buildTicketTypeCard(tt),
                              ),

                            const SizedBox(height: 80),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
          bottomNavigationBar: event != null
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.pureWhite,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.shadowBase.withValues(alpha: 0.06),
                        offset: const Offset(0, -3),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mulai dari',
                                style: TextStyle(
                                  color: AppTheme.slateGray,
                                  fontSize: AppTheme.fontSizeCaption,
                                ),
                              ),
                              Text(
                                ticketTypes.isNotEmpty
                                    ? _formatCurrency(
                                        ticketTypes
                                            .map((t) => t.price)
                                            .reduce((a, b) => a < b ? a : b),
                                      )
                                    : 'Gratis',
                                style: TextStyle(
                                  fontSize: AppTheme.fontSizeCardHeading,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          key: const Key('event-detail-register-button'),
                          onPressed: canRegister
                              ? () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          RegistrationScreen(event: event),
                                    ),
                                  );
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            canRegister ? 'Daftar Sekarang' : 'Tidak tersedia',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: AppTheme.fontSizeButton,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.neutralSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.warmLightGray),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: iconColor.withValues(alpha: 0.12),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.slateGray,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: AppTheme.fontSizeLabel,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketTypeCard(TicketTypeModel ticketType) {
    final isSoldOut = ticketType.isSoldOut;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isSoldOut ? AppTheme.neutralSoft : AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSoldOut
              ? AppTheme.warmLightGray
              : AppTheme.primaryColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      ticketType.name,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeBodyLarge,
                        fontWeight: FontWeight.w600,
                        color: isSoldOut
                            ? AppTheme.slateGray
                            : AppTheme.offBlack,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isSoldOut)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'HABIS',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: AppTheme.fontSizeMicro,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                if (ticketType.description != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    ticketType.description!,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.slateGray,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  isSoldOut
                      ? 'Kuota telah habis terjual'
                      : 'Sisa kuota: ${ticketType.availableQuota} tiket',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: isSoldOut ? AppTheme.neutral : Colors.green.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            _formatCurrency(ticketType.price),
            style: TextStyle(
              fontSize: AppTheme.fontSizeBodyLarge,
              fontWeight: FontWeight.w600,
              color: isSoldOut ? AppTheme.neutral : AppTheme.primaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderFallback() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.secondaryColor, AppTheme.primaryColor],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(Icons.confirmation_number, size: 72, color: AppTheme.onBrand.withValues(alpha: 0.54)),
      ),
    );
  }

}

/// Kerangka halaman detail event.
///
/// Mengikuti susunan konten asli: poster 240 dp, baris badge kategori/tipe,
/// judul, tiga kartu informasi (waktu, lokasi, kontak), blok deskripsi, lalu
/// daftar tipe tiket. Padding 20 dan radius 12 dipakai sama seperti konten
/// asli agar tidak ada pergeseran tata letak saat data tiba.
class _EventDetailSkeleton extends StatelessWidget {
  const _EventDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SkeletonBlock(
        label: 'Memuat detail event',
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: <Widget>[
            const SkeletonBox(height: 240, width: double.infinity, radius: 0),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      SkeletonPill(width: 68, height: 20),
                      SizedBox(width: 8),
                      SkeletonPill(width: 86, height: 20),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const SkeletonLine(height: 22, widthFactor: 0.9),
                  const SizedBox(height: 8),
                  const SkeletonLine(height: 22, widthFactor: 0.55),
                  const SizedBox(height: 18),
                  const _SkeletonInfoTile(),
                  const SizedBox(height: 12),
                  const _SkeletonInfoTile(),
                  const SizedBox(height: 12),
                  const _SkeletonInfoTile(),
                  const SizedBox(height: 36),
                  const SkeletonLine(width: 168, height: 18),
                  const SizedBox(height: 10),
                  const SkeletonText(lines: 4, lastLineFactor: 0.45),
                  const SizedBox(height: 36),
                  const SkeletonLine(width: 120, height: 18),
                  const SizedBox(height: 12),
                  const SkeletonListCard(
                    margin: EdgeInsets.symmetric(vertical: 4),
                    showAvatar: false,
                  ),
                  const SkeletonListCard(
                    margin: EdgeInsets.symmetric(vertical: 4),
                    showAvatar: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kerangka satu kartu informasi (waktu/lokasi/kontak) pada detail event.
class _SkeletonInfoTile extends StatelessWidget {
  const _SkeletonInfoTile();

  @override
  Widget build(BuildContext context) => const SkeletonCard(
    padding: EdgeInsets.all(12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SkeletonCircle(diameter: 36),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SkeletonLine(width: 104, height: 10),
              SizedBox(height: 8),
              SkeletonLine(height: 12, widthFactor: 0.85),
            ],
          ),
        ),
      ],
    ),
  );
}