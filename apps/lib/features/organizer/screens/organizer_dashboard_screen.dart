/// Dashboard Organizer Owner (PRD section 7.4 A, FR-66).
///
/// Halaman utama Organizer: sapaan singkat, peringatan moderasi/revisi, dan
/// daftar event milik Organizer beserta aksinya. Data dimuat dari repository
/// backend yang sama dengan halaman "Event Saya" (bukan data contoh).
///
/// Kartu statistik dan pintasan ganda sengaja tidak ditampilkan: fokus halaman
/// ada pada pengelolaan event. Tim & Staf, Paket, serta Bantuan dibuka dari
/// halaman yang paling relevan (detail event dan Profil).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as core;
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_events/organizer_event_contract.dart';
import '../../../services/organizer_events/organizer_event_fixtures.dart';
import '../../../services/organizer_shell/organizer_shell_service.dart';
import '../events/widgets/organizer_event_poster.dart';
import '../events/widgets/organizer_event_status_chip.dart';
import '../events/widgets/organizer_feedback_view.dart';
import '../shell/organizer_content_frame.dart';
import '../shell/organizer_shell.dart';
// Ilustrasi tiket yang sudah ada di proyek dipakai ulang agar sapaan memiliki
// identitas visual yang sama tanpa menggambar aset baru.
import '../../auth/widgets/auth_visuals.dart';

class OrganizerDashboardScreen extends StatefulWidget {
  const OrganizerDashboardScreen({super.key, this.dashboardService});

  final OrganizerShellService? dashboardService;

  @override
  State<OrganizerDashboardScreen> createState() =>
      _OrganizerDashboardScreenState();
}

class _OrganizerDashboardScreenState extends State<OrganizerDashboardScreen> {
  late final OrganizerShellService _shellService =
      widget.dashboardService ?? OrganizerShellService.instance;

  /// Ruang bawah daftar: tinggi FAB (48) + jarak aman di atas lengkungan
  /// navigasi, agar kartu terakhir beserta tombol Kelola tetap terlihat penuh.
  static const double _fabClearance = 96;

  OrganizerDashboardMetrics? _metrics;
  bool _isLoading = true;
  String? _error;

  /// FAB disembunyikan sementara saat daftar di-scroll ke bawah agar tidak
  /// menutupi informasi kartu (jumlah tiket/peserta dan tombol `Kelola`), lalu
  /// muncul lagi ketika pengguna scroll ke atas atau kembali ke puncak daftar.
  bool _fabHidden = false;

  List<Map<String, dynamic>> get _events =>
      _metrics?.recentEvents ?? const <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _loadMetrics();
  }

  Future<void> _loadMetrics() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final userId = AppConfig.mockMode
          ? OrganizerEventFixtures.demoOwnerId
          : (auth.user?.id ?? '');
      final metrics = await _shellService.getDashboardMetrics(userId);
      if (!mounted) return;
      setState(() => _metrics = metrics);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _createEvent() async {
    final created = await Navigator.pushNamed<bool>(
      context,
      AppRoutes.organizerEventCreate,
    );
    if (created == true && mounted) await _loadMetrics();
  }

  Future<void> _openEvent(String eventId) async {
    await Navigator.pushNamed<void>(
      context,
      AppRoutes.organizerEventDetail.replaceFirst(':id', eventId),
    );
    if (mounted) await _loadMetrics();
  }

  Future<void> _openEventList() async {
    await Navigator.pushNamed<void>(context, AppRoutes.organizerEvents);
    if (mounted) await _loadMetrics();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Pada layar sangat pendek (mis. ponsel landscape) FAB akan menutupi
    // heading dan kartu karena ruang vertikal terbatas. Spesifikasi desain
    // mengizinkan tombol inline di dekat heading untuk kondisi ini; fungsinya
    // tetap sama (membuka form tambah acara). Ponsel kecil portrait (568 dp)
    // tetap memakai FAB seperti referensi.
    final useInlineCreateButton = media.size.height < 600;
    return OrganizerShell(
      currentRoute: AppRoutes.organizerDashboard,
      title: 'Dashboard',
      // Identitas aplikasi tampil di AppBar (kiri) seperti desain referensi:
      // wordmark kecil yang menyatu dengan dashboard, bukan header login.
      brandHeader: true,
      backgroundColor: AppTheme.warmCanvas,
      // Satu dekorasi latar untuk seluruh layar: glow peach kanan-atas melewati
      // AppBar tanpa sambungan, dan glow hangat kiri-bawah di belakang FAB.
      background: const DashboardBackground(),
      // Tombol refresh manual dihapus dari UI; data tetap dimuat otomatis saat
      // halaman dibuka, setelah perubahan data, dan lewat pull-to-refresh.
      floatingActionButton: useInlineCreateButton
          ? null
          : Padding(
              // Jarak aman dari lengkungan navigasi; tepi kanan mengikuti margin
              // standar Scaffold (16 dp) agar sejajar dengan tepi kartu.
              padding: const EdgeInsets.only(bottom: 4),
              // Animasi slide + fade ringan saat FAB disembunyikan ketika
              // daftar digulir ke bawah (tetap dapat diakses kembali dengan
              // menggulir ke atas).
              child: AnimatedSlide(
                offset: _fabHidden ? const Offset(0, 0.35) : Offset.zero,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: _fabHidden ? 0 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: IgnorePointer(
                    ignoring: _fabHidden,
                    child: _CreateEventFab(
                      key: const Key('dashboard-create-event-fab'),
                      onPressed: _createEvent,
                    ),
                  ),
                ),
              ),
            ),
      child: _buildBody(showInlineCreateButton: useInlineCreateButton),
    );
  }

  Widget _buildBody({bool showInlineCreateButton = false}) {
    if (_isLoading) {
      return const OrganizerLoadingView(message: 'Memuat event Anda...');
    }
    if (_error != null) {
      return OrganizerErrorView(message: _error!, onRetry: _loadMetrics);
    }
    // Ornamen latar tidak lagi digambar di sini: dekorasi yang sama dipasang di
    // belakang Scaffold (termasuk AppBar) lewat `OrganizerShell.background`.
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: RefreshIndicator(
        onRefresh: _loadMetrics,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Jarak tepi mengikuti lebar layar: ponsel 16, tablet/web 24.
            final gutter = constraints.maxWidth >= 600 ? 24.0 : 16.0;
            return OrganizerContentFrame(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                // Ruang bawah memberi tempat FAB "Tambah Acara" agar kartu
                // terakhir beserta tombol Kelola tetap terlihat penuh. Saat
                // tombol tampil inline, ruang itu tidak diperlukan.
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  // Jarak atas ringkas: AppBar dashboard menyatu dengan
                  // kanvas (tanpa divider), sesuai referensi.
                  gutter == 16 ? 8 : 16,
                  gutter,
                  showInlineCreateButton ? gutter + 8 : _fabClearance,
                ),
                children: <Widget>[
                  _buildGreeting(),
                  if (_metrics != null &&
                      _metrics!.moderationAlerts.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    ..._metrics!.moderationAlerts.map(_buildModerationAlert),
                  ],
                  // Jarak banner sapaan → judul seksi (referensi ~24 dp dari
                  // tepi bawah banner ke bagian atas teks judul).
                  const SizedBox(height: 16),
                  _buildEventSectionHeader(
                    showInlineCreateButton: showInlineCreateButton,
                  ),
                  // Jarak judul seksi → kartu pertama (referensi ~14 dp).
                  const SizedBox(height: 10),
                  if (_events.isEmpty)
                    _buildEmptyEvents()
                  else
                    ..._events.map(_buildEventTile),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Menyembunyikan FAB saat daftar digulir ke bawah dan menampilkannya kembali
  /// saat digulir ke atas, sehingga tombol tidak menutupi jumlah tiket/peserta
  /// maupun tombol `Kelola` pada kartu yang sedang dibaca.
  bool _handleScrollNotification(ScrollNotification notification) {
    // Abaikan notifikasi dari scroll view bersarang (mis. di dalam dialog).
    if (notification.depth != 0) return false;
    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      // Pada layar pendek (mis. 320x568) ruang vertikal terbatas, sehingga FAB
      // disembunyikan pada gulir ke arah mana pun agar tidak menutupi kartu
      // yang sedang dibaca. Pada layar normal FAB hanya sembunyi saat digulir
      // ke bawah dan kembali saat digulir ke atas.
      final bool compactViewport = MediaQuery.sizeOf(context).height < 640;
      final bool hide = compactViewport ? delta.abs() > 2 : delta > 2;
      final bool show = !compactViewport && delta < -2;
      if (hide && !_fabHidden) {
        setState(() => _fabHidden = true);
      } else if (show && _fabHidden) {
        setState(() => _fabHidden = false);
      }
    } else if (notification is ScrollEndNotification) {
      // Kembali ke puncak daftar: FAB selalu tampil.
      if (notification.metrics.pixels <= 0 && _fabHidden) {
        setState(() => _fabHidden = false);
      }
    }
    return false;
  }

  Widget _buildGreeting() {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        final name = auth.user?.name.trim() ?? '';
        final displayName = name.isEmpty ? 'Penyelenggara' : name;
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            // Ilustrasi tiket mengikuti referensi (± 120 dp) dan digambar
            // absolut di kanan sebagai ornamen, sehingga hanya sebagian
            // lebarnya yang perlu disisakan untuk teks. Kolom teks jadi selebar
            // referensi (~229 dp) dan deskripsi tetap dua baris.
            // Hanya pada banner sangat sempit ilustrasi disembunyikan agar
            // deskripsi tetap terbaca.
            final illustration = width < 270
                ? 0.0
                : (width * 0.33).clamp(88.0, 120.0);
            // Ruang teks yang disisakan: 80 % lebar ilustrasi, karena tepi
            // gambarnya transparan dan boleh sedikit menumpuk.
            final illustrationGap = illustration * 0.8;
            final radius = BorderRadius.circular(20);
            return Container(
              key: const Key('dashboard-greeting'),
              width: double.infinity,
              // Tinggi minimum 130 dp seperti referensi; tetap tumbuh bila teks
              // membesar (aksesibilitas) agar tidak terpotong.
              constraints: const BoxConstraints(minHeight: 130),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: radius,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.18),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                // Konten teks berada di tengah vertikal banner (bukan menempel
                // di atas) sehingga ruang kosong atas-bawah seimbang.
                alignment: Alignment.center,
                children: <Widget>[
                  // Cahaya hangat dekoratif agar gradasi tidak terasa datar.
                  Positioned(
                    right: -28,
                    top: -44,
                    child: IgnorePointer(
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: <Color>[
                              AppTheme.pureWhite.withValues(alpha: 0.16),
                              AppTheme.pureWhite.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Lengkung tipis sebagai ornamen latar kartu.
                  Positioned(
                    right: -width * 0.18,
                    bottom: -width * 0.42,
                    child: IgnorePointer(
                      child: Container(
                        width: width * 0.8,
                        height: width * 0.8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.pureWhite.withValues(alpha: 0.14),
                            width: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (illustration > 0)
                    // Menempel ke tepi kanan banner dan sedikit terpotong,
                    // seperti referensi; tidak menangkap sentuhan.
                    Positioned(
                      right: -illustration * 0.06,
                      top: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: TicketIllustration(size: illustration),
                        ),
                      ),
                    ),
                  Padding(
                    // Padding mengikuti referensi: teks sapaan sejajar dengan
                    // padding kartu acara (kiri 18), atas/bawah 20.
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Halo, $displayName 👋',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppTheme.pureWhite,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Kelola event, tiket, dan check-in dari satu '
                                'tempat.',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.pureWhite.withValues(
                                    alpha: 0.94,
                                  ),
                                  fontSize: 14.5,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Ruang untuk ilustrasi agar teks tidak menimpanya.
                        if (illustration > 0) SizedBox(width: illustrationGap),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildModerationAlert(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.warningColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.warningColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.info_outline,
            size: 18,
            color: AppTheme.warningColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 12.5, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventSectionHeader({bool showInlineCreateButton = false}) {
    final title = Text(
      'Event Milik Saya',
      // Dua baris agar pada ponsel sempit (320 dp) judul tidak terpotong
      // elipsis hanya karena tautan "Lihat semua" berada di baris yang sama.
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        fontSize: 18,
        letterSpacing: -0.3,
        // Tinggi baris dirapatkan agar jarak visual ke banner dan kartu tetap
        // konsisten (kotak teks tidak menyisakan ruang kosong berlebih).
        height: 1.25,
        color: AppTheme.offBlack,
      ),
    );
    // Tautan `Lihat semua` dibuat sebagai pill transparan berukuran intrinsik
    // (bukan `TextButton` yang dapat direntangkan oleh baris induk) agar judul
    // seksi tetap satu baris pada ponsel sempit. Ripple, area sentuh, dan
    // fungsinya sama seperti sebelumnya.
    final seeAll = Semantics(
      button: true,
      label: 'Lihat semua event',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: const Key('dashboard-open-event-list'),
          onTap: _openEventList,
          borderRadius: BorderRadius.circular(10),
          splashColor: AppTheme.primaryColor.withValues(alpha: 0.10),
          child: const Padding(
            // Tinggi pill ± 32 dp agar sejajar dengan teks judul seksi.
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Lihat semua',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryColor,
                  ),
                ),
                SizedBox(width: 2),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (showInlineCreateButton) {
      // Layar pendek: tombol tambah acara ditempatkan inline di dekat heading
      // agar tidak menutupi konten (FAB disembunyikan pada kondisi ini).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: title),
              seeAll,
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: _InlineCreateEventButton(onPressed: _createEvent),
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(child: title),
        const SizedBox(width: 8),
        seeAll,
      ],
    );
  }

  Widget _buildEmptyEvents() {
    final theme = Theme.of(context);
    return Container(
      key: const Key('dashboard-events-empty'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.subtleGray),
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.softTerracottaBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_available_outlined,
              size: 32,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Belum ada event',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Buat event pertama Anda, lengkapi kategori tiket, lalu ajukan '
            'moderasi untuk mulai menjual tiket.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppTheme.slateGray,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _createEvent,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Buat event pertama'),
          ),
        ],
      ),
    );
  }

  /// Kartu acara pada dashboard: header bergradasi + informasi ringkas.
  ///
  /// Seluruh data tetap berasal dari backend (`recentEvents`); tidak ada angka
  /// atau status yang dihitung ulang di sini.
  Widget _buildEventTile(Map<String, dynamic> event) {
    final eventId = event['id'] as String? ?? '';
    return _DashboardEventCard(event: event, onOpen: () => _openEvent(eventId));
  }
}

/// Kartu acara dashboard.
///
/// Susunan mengikuti referensi desain: banner bergradasi (kategori, mode acara,
/// ilustrasi tiket di tengah), lalu nama acara di kiri dengan badge status
/// publikasi di kanan, tanggal, lokasi, jumlah tiket/peserta, dan tombol
/// `Kelola` di kanan bawah.
class _DashboardEventCard extends StatelessWidget {
  const _DashboardEventCard({required this.event, required this.onOpen});

  final Map<String, dynamic> event;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final eventId = event['id'] as String? ?? '';
    final title = (event['title'] as String?)?.trim() ?? '';
    final location = (event['location'] as String?)?.trim() ?? '';
    final category = (event['category'] as String?)?.trim() ?? '';
    final posterUrl = (event['poster_url'] as String?)?.trim() ?? '';
    final rawEventType = (event['event_type'] as String?)?.trim() ?? '';
    final eventType = rawEventType.isEmpty
        ? OrganizerEventFormat.offline
        : rawEventType;
    final status = event['status'] as String? ?? OrganizerEventStatus.draft;
    final date = core.DateUtils.formatDate(
      DateTime.tryParse(event['start_date'] as String? ?? ''),
    );
    final ticketsSold = event['tickets_sold'] as int? ?? 0;
    final participants = event['participants'] as int? ?? 0;
    final locationIcon = eventType == OrganizerEventFormat.offline
        ? Icons.location_on_outlined
        : Icons.videocam_outlined;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(16),
        // Referensi tidak memakai garis tepi; kartu dipisahkan dari kanvas
        // hangat hanya dengan shadow lembut.
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.offBlack.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('dashboard-event-$eventId'),
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Header 92 dp: badge kategori kiri-atas, badge mode kanan-atas,
              // lalu ikon tiket + nama acara di kiri-bawah (sesuai referensi).
              OrganizerEventPoster(
                posterUrl: posterUrl,
                eventType: eventType,
                category: category,
                height: 92,
                title: title.isEmpty ? 'Tanpa judul' : title,
                scrim: true,
              ),
              Padding(
                // Padding mengikuti referensi: kiri sejajar ikon jadwal (16),
                // kanan lebih rapat agar pill `Kelola` duduk dekat tepi kartu.
                // Bawah 3 dp hanya menyisakan area sentuh pill (44 dp); pill
                // yang terlihat tetap berjarak sama ke divider dan ke tepi
                // bawah kartu (lihat `_ManageEventButton`).
                padding: const EdgeInsets.fromLTRB(16, 15, 10, 3),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Layar sangat sempit: tombol Kelola turun ke baris sendiri
                    // agar tidak berdesakan dengan jumlah tiket/peserta.
                    final stackFooter = constraints.maxWidth < 230;
                    // Layar sempit: badge status turun ke bawah lokasi agar
                    // tidak menekan teks tanggal/lokasi.
                    final stackStatus = constraints.maxWidth < 210;
                    final schedule = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _EventInfoLine(
                          icon: Icons.calendar_month_outlined,
                          text: date,
                        ),
                        const SizedBox(height: 4),
                        _EventInfoLine(
                          icon: locationIcon,
                          text: location.isEmpty ? '-' : location,
                          maxLines: 2,
                        ),
                      ],
                    );
                    final statusChip = OrganizerEventStatusChip(status: status);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (stackStatus) ...<Widget>[
                          schedule,
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: statusChip,
                          ),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              // Tanggal & lokasi di kiri.
                              Expanded(child: schedule),
                              const SizedBox(width: 8),
                              // Badge publikasi sejajar baris tanggal (kanan).
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * 0.6,
                                ),
                                child: statusChip,
                              ),
                            ],
                          ),
                        // Jarak divider ke pill dan pill ke tepi bawah kartu
                        // dibuat sama (3 dp + 7 dp) agar tombol `Kelola`
                        // benar-benar berada di tengah area footer.
                        const Padding(
                          padding: EdgeInsets.only(top: 8, bottom: 3),
                          child: Divider(height: 1),
                        ),
                        _buildFooter(
                          ticketsSold: ticketsSold,
                          participants: participants,
                          stacked: stackFooter,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Area ringkasan tiket/peserta (kiri) beserta tombol `Kelola` (kanan bawah).
  Widget _buildFooter({
    required int ticketsSold,
    required int participants,
    required bool stacked,
  }) {
    final counts = Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        _EventMetric(
          icon: Icons.confirmation_number_outlined,
          label: '$ticketsSold tiket',
        ),
        _EventMetric(
          icon: Icons.people_outline,
          label: '$participants peserta',
        ),
      ],
    );
    final manage = _ManageEventButton(onPressed: onOpen);
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          counts,
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerRight, child: manage),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: counts),
        const SizedBox(width: 12),
        manage,
      ],
    );
  }
}

/// Satu baris informasi jadwal/lokasi pada kartu acara.
class _EventInfoLine extends StatelessWidget {
  const _EventInfoLine({
    required this.icon,
    required this.text,
    this.maxLines = 1,
  });

  final IconData icon;
  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Ikon disejajarkan dengan baris pertama teks, bukan ke tengah blok,
        // agar lokasi dua baris tetap rapi.
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: AppTheme.primaryColor),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.slateGray,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

/// Informasi ringkas jumlah tiket/peserta dengan ikon.
class _EventMetric extends StatelessWidget {
  const _EventMetric({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 16, color: AppTheme.offBlack.withValues(alpha: 0.7)),
        const SizedBox(width: 6),
        // `Flexible` + ellipsis mencegah overflow ketika ruang kartu menyempit
        // atau ukuran teks sistem diperbesar.
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.2,
              color: AppTheme.offBlack,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

/// Tombol `Kelola` berbentuk pill dengan aksen terracotta lembut.
///
/// Pill yang terlihat 30 dp (sedikit lebih kecil dari sebelumnya) dipusatkan di
/// dalam area sentuh 44 dp. Karena area sentuh mengisi seluruh ruang antara
/// divider dan tepi bawah kartu, jarak pill ke divider dan ke tepi bawah kartu
/// otomatis sama besar — tombol duduk tepat di tengah area footer tanpa
/// mengubah ukuran kartu maupun informasi jumlah tiket/peserta.
class _ManageEventButton extends StatelessWidget {
  const _ManageEventButton({required this.onPressed});

  final VoidCallback onPressed;

  /// Tinggi area sentuh; tetap nyaman untuk jari pada perangkat mobile.
  static const double _tapTargetHeight = 44;

  /// Tinggi pill yang terlihat (visual).
  static const double _pillHeight = 30;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(_pillHeight / 2);
    return SizedBox(
      height: _tapTargetHeight,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('dashboard-event-manage'),
          onTap: onPressed,
          borderRadius: radius,
          splashColor: AppTheme.primaryColor.withValues(alpha: 0.12),
          highlightColor: Colors.transparent,
          // `Center` mengecil mengikuti lebar pill (Row memberi constraint
          // lebar tak terbatas) dan memusatkan pill secara vertikal.
          child: Center(
            child: Container(
              key: const Key('dashboard-event-manage-pill'),
              height: _pillHeight,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppTheme.softPeachBg,
                borderRadius: radius,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Kelola',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right,
                    size: 15,
                    color: AppTheme.primaryColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Extended FAB `Tambah Acara` dengan gradasi hitam → oranye.
///
/// Memakai [AppTheme.actionGradient] agar identitas tombol utama konsisten
/// dengan halaman lain. Callback pembuatan event diteruskan apa adanya.
class _CreateEventFab extends StatefulWidget {
  const _CreateEventFab({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_CreateEventFab> createState() => _CreateEventFabState();
}

class _CreateEventFabState extends State<_CreateEventFab> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: DecoratedBox(
          decoration: BoxDecoration(
            // Referensi: hitam pekat di kiri, oranye terang di kanan.
            gradient: AppTheme.actionGradient,
            borderRadius: radius,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppTheme.primaryColor.withValues(
                  alpha: _pressed ? 0.2 : 0.34,
                ),
                blurRadius: _pressed ? 10 : 20,
                offset: Offset(0, _pressed ? 3 : 8),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              onTap: widget.onPressed,
              borderRadius: radius,
              splashColor: AppTheme.pureWhite.withValues(alpha: 0.14),
              highlightColor: AppTheme.pureWhite.withValues(alpha: 0.06),
              child: ConstrainedBox(
                // Tinggi 48 dp sesuai referensi (bentuk pill penuh).
                constraints: const BoxConstraints(minHeight: 48),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.add, size: 22, color: AppTheme.pureWhite),
                      SizedBox(width: 8),
                      Text(
                        'Tambah Acara',
                        style: TextStyle(
                          color: AppTheme.pureWhite,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol "Tambah Acara" inline untuk layar pendek (landscape ponsel).
///
/// Memakai gradasi yang sama dengan FAB agar identitas visual tetap konsisten;
/// hanya posisinya yang berbeda agar tidak menutupi daftar acara.
class _InlineCreateEventButton extends StatelessWidget {
  const _InlineCreateEventButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: Ink(
        decoration: BoxDecoration(
          gradient: AppTheme.actionGradient,
          borderRadius: radius,
        ),
        child: InkWell(
          key: const Key('dashboard-create-event-inline'),
          onTap: onPressed,
          borderRadius: radius,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.add, size: 20, color: AppTheme.pureWhite),
                SizedBox(width: 8),
                Text(
                  'Tambah Acara',
                  style: TextStyle(
                    color: AppTheme.pureWhite,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dekorasi latar Dashboard sebagai satu bidang penuh layar.
///
/// Dipasang di **belakang** [Scaffold] (lihat `OrganizerShell.background`)
/// sehingga glow di belakang wordmark `E Ticket.` dan ikon notifikasi
/// menyambung langsung ke area banner dan konten — tidak ada bidang background
/// terpisah yang terpotong pada batas AppBar.
class DashboardBackground extends StatelessWidget {
  const DashboardBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand(
      child: CustomPaint(painter: DashboardBackgroundPainter()),
    );
  }
}

/// Ornamen latar Dashboard.
///
/// Mengikuti referensi desain: kanvas off-white hangat (#FEFBFA) dengan glow
/// peach lembut di kanan atas (menyambung AppBar) dan glow hangat di kiri bawah
/// (di belakang FAB), ditambah dua lingkaran samar sebagai ornamen dekoratif.
/// Semua elemen memakai warna [AppTheme] dengan opacity rendah sehingga terbaca
/// sebagai dekorasi, bukan objek; painter hanya menggambar dan tidak menangkap
/// sentuhan (dibungkus `IgnorePointer` oleh pemanggil).
class DashboardBackgroundPainter extends CustomPainter {
  const DashboardBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    if (w <= 0 || h <= 0) return;

    // 0. Kanvas hangat sebagai dasar satu-satunya bidang halaman.
    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.warmCanvas);

    // Warna glow diturunkan dari aksen oranye tema (peach hangat), bukan
    // terracotta pekat, agar latar terbaca sebagai dekorasi lembut.
    const Color glowColor = Color(0xFFFD9A55);

    // 1. Glow peach kanan atas: pusatnya di atas tepi layar sehingga gradasi
    //    menyapu dari area wordmark/ikon notifikasi dan memudar sebelum
    //    mencapai tengah layar. Opacity rendah agar terbaca sebagai dekorasi.
    _drawGlow(
      canvas,
      center: Offset(w * 0.87, -h * 0.18),
      radius: w * 0.76,
      color: glowColor,
      opacities: const <double>[0.30, 0.24, 0.17, 0.07, 0.02, 0],
      stops: const <double>[0, 0.45, 0.58, 0.72, 0.85, 1],
    );

    // 2. Ornamen lingkaran samar kanan atas: hanya busurnya yang terlihat di
    //    area header (sebagian tertutup banner), sesuai referensi.
    _drawCircleOutline(
      canvas,
      center: Offset(w * 0.87, -h * 0.18),
      radius: w * 0.76,
      color: AppTheme.primaryColor,
      opacity: 0.04,
    );

    // 3. Glow hangat kiri bawah: sapuan peach lebar dari sudut kiri bawah ke
    //    atas, di belakang tombol Tambah Acara dan bottom navigation.
    _drawGlow(
      canvas,
      center: Offset(-w * 0.06, h * 1.02),
      radius: w * 0.72,
      radiusY: w * 0.40,
      color: glowColor,
      opacities: const <double>[0.95, 0.82, 0.70, 0.62, 0.44, 0.22, 0],
      stops: const <double>[0, 0.45, 0.62, 0.72, 0.86, 0.90, 1],
    );

    // 4. Ornamen lingkaran samar kiri bawah sebagai penyeimbang komposisi.
    _drawCircleOutline(
      canvas,
      center: Offset(-w * 0.06, h * 1.02),
      radius: w * 0.72,
      radiusY: w * 0.40,
      color: AppTheme.primaryColor,
      opacity: 0.05,
    );
  }

  /// Glow radial lembut dengan pusat dan radius tertentu.
  ///
  /// Bila [radiusY] diisi dan berbeda dari [radius], bentuknya menjadi elips
  /// (lebar mengikuti layar, pendek secara vertikal) seperti sapuan cahaya pada
  /// referensi.
  void _drawGlow(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required List<double> opacities,
    required List<double> stops,
    double? radiusY,
  }) {
    if (radius <= 0) return;
    final colors = <Color>[
      for (final opacity in opacities) color.withValues(alpha: opacity),
    ];
    final shader = RadialGradient(
      colors: colors,
      stops: stops,
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));

    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (radiusY != null && radiusY > 0 && radiusY != radius) {
      canvas.scale(1, radiusY / radius);
    }
    canvas.drawCircle(Offset.zero, radius, Paint()..shader = shader);
    canvas.restore();
  }

  /// Tepi lingkaran (atau elips) tipis sebagai ornamen latar.
  void _drawCircleOutline(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required double opacity,
    double? radiusY,
  }) {
    if (radius <= 0) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (radiusY != null && radiusY > 0 && radiusY != radius) {
      canvas.scale(1, radiusY / radius);
    }
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color.withValues(alpha: opacity),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(DashboardBackgroundPainter oldDelegate) => false;
}
