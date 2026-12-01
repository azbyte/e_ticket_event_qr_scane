/// Super Admin Overview Dashboard (PRD sections 6.2, 7.6 A, FR-80 s.d. FR-85).
///
/// Business metrics, event operational counts, revenue vs gross sales distinction,
/// period filters, and visual progress charts.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../features/notifications/screens/notification_list_screen.dart';
import '../../../models/admin/admin_transaction_revenue_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../services/admin/admin_revenue_service.dart';
import '../../../services/organizer_events/organizer_event_repository_factory.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

bool get _isTestEnvironment {
  try {
    return WidgetsBinding.instance.runtimeType.toString().contains('Test');
  } catch (_) {
    return true;
  }
}

Map<String, dynamic> _asMap(Object? value) =>
    value is Map<String, dynamic> ? value : const <String, dynamic>{};

double _asDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

int _asInt(Object? value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

/// Satu titik data tren mingguan dari `GET /api/admin/overview` (`trends`).
class PlatformTrendPoint {
  const PlatformTrendPoint({
    required this.weekStart,
    required this.gross,
    required this.revenue,
    required this.transactions,
  });

  final DateTime? weekStart;
  final double gross;
  final double revenue;
  final int transactions;
}

/// Ringkasan keuangan & operasional konsol Admin.
///
/// Nilai pada mode API berasal dari agregasi PostgreSQL
/// (`GET /api/admin/overview` + `GET /api/revenue/admin/summary`). Tidak ada
/// angka contoh/hardcoded: sebelum data database diterima seluruh metrik
/// bernilai 0 ([PlatformRevenueSummary.empty]).
class PlatformRevenueSummary {
  final AdminRevenueSummary revenue;
  final int totalOrders;
  final int totalTicketsIssued;
  final int totalOrganizers;
  final int totalParticipants;
  final int totalCheckIns;
  final int eventsTotal;
  final int eventsPublished;
  final int eventsPendingReview;
  final int eventsRejected;
  final int eventsDraft;
  final int eventsSuspended;
  final List<PlatformTrendPoint> trends;

  const PlatformRevenueSummary({
    required this.revenue,
    this.totalOrders = 0,
    this.totalTicketsIssued = 0,
    this.totalOrganizers = 0,
    this.totalParticipants = 0,
    this.totalCheckIns = 0,
    this.eventsTotal = 0,
    this.eventsPublished = 0,
    this.eventsPendingReview = 0,
    this.eventsRejected = 0,
    this.eventsDraft = 0,
    this.eventsSuspended = 0,
    this.trends = const [],
  });

  static const AdminRevenueSummary _zeroRevenue = AdminRevenueSummary(
    grossTicketSales: 0,
    ticketCommissionRevenue: 0,
    packageRevenue: 0,
    totalPlatformRevenue: 0,
    totalTicketOrders: 0,
    totalPackageInvoices: 0,
    period: 'all',
  );

  /// Ringkasan kosong untuk mode API sebelum respons database diterima.
  factory PlatformRevenueSummary.empty() =>
      const PlatformRevenueSummary(revenue: _zeroRevenue);

  /// Ringkasan dari data revenue lokal; hanya dipakai mode demo (`MOCK_MODE`)
  /// dan widget test. Jumlah event dihitung dari daftar event yang diberikan.
  factory PlatformRevenueSummary.fromRevenue(
    AdminRevenueSummary revenue, {
    List<Map<String, dynamic>> events = const [],
  }) {
    var pending = 0;
    var published = 0;
    var rejected = 0;
    var draft = 0;
    var suspended = 0;
    for (final event in events) {
      final status = event['status']?.toString().toLowerCase() ?? '';
      if (status == AppConstants.eventStatusPendingReview) {
        pending += 1;
      } else if (status == AppConstants.eventStatusPublished ||
          status == AppConstants.eventStatusApproved) {
        published += 1;
      } else if (status == AppConstants.eventStatusRejected) {
        rejected += 1;
      } else if (status == AppConstants.eventStatusSuspended) {
        suspended += 1;
      } else {
        draft += 1;
      }
    }
    return PlatformRevenueSummary(
      revenue: revenue,
      totalOrders: revenue.totalTicketOrders,
      eventsTotal: events.length,
      eventsPublished: published,
      eventsPendingReview: pending,
      eventsRejected: rejected,
      eventsDraft: draft,
      eventsSuspended: suspended,
    );
  }

  /// Membaca payload `overview` dari `GET /api/admin/overview`.
  ///
  /// Bentuk respons backend (`adminOverviewController`):
  /// `{ events: {total, published, pending_review, ...}, active_organizers,
  ///    total_orders, tickets_sold, total_participants, total_check_ins,
  ///    financials: {gross_amount, commission_amount, service_fee,
  ///                 platform_revenue, organizer_net_amount}, trends: [...] }`.
  factory PlatformRevenueSummary.fromOverview(
    Map<String, dynamic> overview, {
    AdminRevenueSummary? fallbackRevenue,
  }) {
    final financials = _asMap(overview['financials']);
    final events = _asMap(overview['events']);

    final gross = _asDouble(
      financials['gross_amount'],
      fallbackRevenue?.grossTicketSales ?? 0,
    );
    final commission = _asDouble(
      financials['commission_amount'],
      fallbackRevenue?.ticketCommissionRevenue ?? 0,
    );
    final packageRevenue = fallbackRevenue?.packageRevenue ?? 0;
    // `platform_revenue` sudah mencakup komisi + biaya layanan + paket.
    final platformRevenue = financials.containsKey('platform_revenue')
        ? _asDouble(financials['platform_revenue'])
        : commission + packageRevenue;
    final orders = _asInt(
      overview['total_orders'],
      fallbackRevenue?.totalTicketOrders ?? 0,
    );

    final rev = AdminRevenueSummary(
      period: fallbackRevenue?.period ?? 'all',
      grossTicketSales: gross,
      ticketCommissionRevenue: commission,
      packageRevenue: packageRevenue,
      totalPlatformRevenue: platformRevenue,
      totalTicketOrders: orders,
      totalPackageInvoices: fallbackRevenue?.totalPackageInvoices ?? 0,
    );

    final trends = <PlatformTrendPoint>[];
    final rawTrends = overview['trends'];
    if (rawTrends is List) {
      for (final item in rawTrends) {
        final row = _asMap(item);
        if (row.isEmpty) continue;
        trends.add(
          PlatformTrendPoint(
            weekStart: DateTime.tryParse(row['week']?.toString() ?? ''),
            gross: _asDouble(row['gross']),
            revenue: _asDouble(row['revenue']),
            transactions: _asInt(row['transactions']),
          ),
        );
      }
    }

    return PlatformRevenueSummary(
      revenue: rev,
      totalOrders: orders,
      totalTicketsIssued: _asInt(overview['tickets_sold']),
      totalOrganizers: _asInt(overview['active_organizers']),
      totalParticipants: _asInt(overview['total_participants']),
      totalCheckIns: _asInt(overview['total_check_ins']),
      eventsTotal: _asInt(events['total']),
      eventsPublished: _asInt(events['published']),
      eventsPendingReview: _asInt(events['pending_review']),
      eventsRejected: _asInt(events['rejected']),
      eventsDraft: _asInt(events['draft']),
      eventsSuspended: _asInt(events['suspended']),
      trends: trends,
    );
  }
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.eventsLoader, this.embedded = false});

  final Future<List<Map<String, dynamic>>> Function()? eventsLoader;

  /// `true` bila halaman dirender sebagai tab (kerangka halaman sudah
  /// disediakan `AdminTabController`), sehingga halaman ini hanya
  /// mengembalikan isi tanpa AppBar/navigasi sendiri.
  final bool embedded;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  String _selectedPeriod = '30d'; // today, 7d, 30d, this_month, all
  late Future<List<Map<String, dynamic>>> _eventsFuture;
  late PlatformRevenueSummary _summary;
  bool _summaryLoading = false;
  String? _summaryError;

  @override
  void initState() {
    super.initState();
    _summary = PlatformRevenueSummary.empty();
    _reload();
  }

  Future<List<Map<String, dynamic>>> _loadEvents() async {
    if (widget.eventsLoader != null) {
      return widget.eventsLoader!();
    }
    // API mode adalah default: event platform dibaca dari GET /api/events
    // (admin-only) melalui repository yang sama dengan layar moderasi. Mock
    // hanya dipakai bila MOCK_MODE=true diminta eksplisit sebagai demo.
    final events = await createOrganizerEventRepository().listPlatformEvents();
    return events.map((event) => event.toJson()).toList(growable: false);
  }

  void _reload() {
    final useLocalSnapshot = AppConfig.mockMode || _isTestEnvironment;
    setState(() {
      _eventsFuture = _loadEvents();
      _summaryError = null;
      if (useLocalSnapshot) {
        // Mode demo/test: angka berasal dari fixture lokal, bukan database.
        _summary = PlatformRevenueSummary.fromRevenue(
          AdminRevenueService.instance.getRevenueSummarySnapshot(
            period: _selectedPeriod,
          ),
        );
        _summaryLoading = false;
      } else {
        // Mode API: jangan tampilkan angka contoh; mulai dari nol sampai
        // agregasi database diterima.
        _summary = PlatformRevenueSummary.empty();
        _summaryLoading = true;
      }
    });
    if (!useLocalSnapshot) {
      _loadOverviewFromApi();
    }
  }

  /// Rentang tanggal untuk filter periode (`GET /api/admin/overview?from&to`).
  Map<String, dynamic>? _periodQuery(String period) {
    final now = DateTime.now();
    DateTime? start;
    switch (period) {
      case 'today':
        start = DateTime(now.year, now.month, now.day);
      case '7d':
        start = now.subtract(const Duration(days: 7));
      case '30d':
        start = now.subtract(const Duration(days: 30));
      case 'this_month':
        start = DateTime(now.year, now.month);
      case 'all':
      default:
        start = null;
    }
    if (start == null) return null;
    return {
      'from': start.toUtc().toIso8601String(),
      'to': now.toUtc().toIso8601String(),
    };
  }

  Future<void> _loadOverviewFromApi() async {
    final period = _selectedPeriod;
    try {
      // Hitungan operasional & keuangan platform berasal dari agregasi
      // PostgreSQL pada /admin/overview.
      final response = await ApiClient().get(
        '/admin/overview',
        query: _periodQuery(period),
      );
      final overview = response['overview'];
      if (!mounted || period != _selectedPeriod) return;
      if (overview is! Map<String, dynamic>) {
        setState(() {
          _summaryLoading = false;
          _summaryError = 'Respons /admin/overview tidak valid.';
        });
        return;
      }

      // Rincian tiket vs paket langganan diambil terpisah; kegagalan endpoint
      // ini tidak boleh menghapus angka utama yang sudah valid dari database.
      AdminRevenueSummary? revenue;
      try {
        revenue = await AdminRevenueService.instance.getRevenueSummary(
          period: period,
        );
      } catch (_) {
        revenue = null;
      }
      if (!mounted || period != _selectedPeriod) return;

      setState(() {
        _summary = PlatformRevenueSummary.fromOverview(
          overview,
          fallbackRevenue: revenue,
        );
        _summaryLoading = false;
        _summaryError = null;
      });
    } catch (error) {
      if (!mounted || period != _selectedPeriod) return;
      setState(() {
        _summaryLoading = false;
        _summaryError = 'Gagal memuat ringkasan dari database.';
      });
    }
  }

  String _formatCurrency(double amount) {
    final str = amount.toStringAsFixed(0);
    final chars = str.split('').reversed.toList();
    final parts = <String>[];
    for (int i = 0; i < chars.length; i++) {
      if (i > 0 && i % 3 == 0) parts.add('.');
      parts.add(chars[i]);
    }
    return 'Rp ${parts.reversed.join()}';
  }

  /// Banner sapaan Dashboard.
  ///
  /// Memakai gradasi identitas aplikasi ([AppTheme.brandGradient]) seperti
  /// banner sapaan halaman Organizer, sehingga kedua peran memakai header kartu
  /// yang sama bentuknya. Isi teks tidak berubah: nama, email, dan peran admin.
  Widget _buildWelcomeBanner() {
    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        final name = auth.user?.name ?? 'Administrator';
        final email = auth.user?.email ?? 'Administrator';
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            // Ruang sempit (mis. ponsel 320 dp atau teks sistem diperbesar):
            // lencana kanan disembunyikan agar teks tetap terbaca penuh.
            final showBadge = width >= 300;
            return Container(
              key: const Key('admin-dashboard-greeting'),
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 128),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.18),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  // Cahaya hangat dekoratif agar gradasi tidak terasa datar.
                  Positioned(
                    right: -30,
                    top: -46,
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Selamat datang, $name',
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
                                '$email â€¢ Administrator Platform-Wide',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.pureWhite.withValues(
                                    alpha: 0.94,
                                  ),
                                  fontSize: 13.5,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showBadge) ...<Widget>[
                          const SizedBox(width: 12),
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppTheme.pureWhite.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.admin_panel_settings,
                              color: AppTheme.pureWhite,
                              size: 26,
                            ),
                          ),
                        ],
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

  /// Filter periode metrik (FR-84) pada permukaan kartu.
  ///
  /// Nilai, daftar periode, dan pemuatan ulang data tetap sama; pada layar
  /// sempit label dan dropdown disusun bertingkat agar tidak berdesakan.
  Widget _buildPeriodFilter() {
    return AdminCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 420;
          final label = Row(
            mainAxisSize: MainAxisSize.min,
            children: const <Widget>[
              Icon(
                Icons.date_range_outlined,
                size: 18,
                color: AppTheme.primaryColor,
              ),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Filter Periode Metrik',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.offBlack,
                  ),
                ),
              ),
            ],
          );
          final dropdown = AdminDropdownField<String>(
            value: _selectedPeriod,
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem(value: 'today', child: Text('Hari Ini')),
              DropdownMenuItem(value: '7d', child: Text('7 Hari Terakhir')),
              DropdownMenuItem(value: '30d', child: Text('30 Hari Terakhir')),
              DropdownMenuItem(value: 'this_month', child: Text('Bulan Ini')),
              DropdownMenuItem(value: 'all', child: Text('Semua Waktu')),
            ],
            onChanged: (val) {
              if (val == null || val == _selectedPeriod) return;
              _selectedPeriod = val;
              // Muat ulang dari API untuk periode baru. Pada mode demo/test
              // angka tetap berasal dari snapshot lokal.
              _reload();
            },
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                label,
                const SizedBox(height: 8),
                dropdown,
              ],
            );
          }
          return Row(
            children: <Widget>[
              Expanded(child: label),
              const SizedBox(width: 12),
              dropdown,
            ],
          );
        },
      ),
    );
  }

  /// Aksi AppBar halaman utama Admin: pintasan profil dan notifikasi.
  ///
  /// Perilaku tidak berubah: avatar membuka Profil Administrator dan ikon
  /// lonceng membuka daftar notifikasi.
  List<Widget> _buildAppBarActions(BuildContext context) {
    return <Widget>[
      Consumer<AuthProvider>(
        builder: (context, auth, _) {
          final name = auth.user?.name ?? 'Admin';
          return IconButton(
            tooltip: 'Profil',
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.adminProfile),
            icon: CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.softPeachBg,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'A',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryColor,
                ),
              ),
            ),
          );
        },
      ),
      IconButton(
        tooltip: 'Notifikasi',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const NotificationListScreen(),
          ),
        ),
        icon: const Icon(Icons.notifications_outlined),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Kerangka (AppBar bersama dan navigasi) disediakan AdminShell. Saat halaman
    // ini menjadi tab, controller sudah membungkusnya dengan kerangka tersebut.
    final content = RefreshIndicator(
      onRefresh: () async => _reload(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AdminSurface.gutterFor(constraints.maxWidth);
          return AdminContentFrame(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                gutter,
                gutter == 16 ? 8 : 16,
                gutter,
                32,
              ),
              children: <Widget>[
                _buildWelcomeBanner(),
                const SizedBox(height: 16),
                _buildPeriodFilter(),
                const SizedBox(height: 12),

                // Status ringkasan dari database: jangan sembunyikan kegagalan
                // API agar admin tahu angka yang tampil benar-benar berasal
                // dari DB.
                if (_summaryError != null)
                  AdminInfoBanner(
                    tone: AdminTone.danger,
                    icon: Icons.cloud_off,
                    message:
                        '${_summaryError!} Metrik ditampilkan 0 sampai data '
                        'database berhasil dimuat.',
                    actionLabel: 'Muat ulang',
                    onAction: _reload,
                  )
                else if (_summaryLoading)
                  const AdminInfoBanner(
                    tone: AdminTone.neutral,
                    icon: Icons.sync,
                    message: 'Memuat ringkasan dari database...',
                    showProgress: true,
                  ),

                // Future Builder for Event Data
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _eventsFuture,
                  builder: (context, snapshot) {
                    final isLoading =
                        snapshot.connectionState == ConnectionState.waiting;
                    final events = snapshot.data ?? [];
                    if (snapshot.hasError) {
                      return AdminErrorView(
                        title: 'Gagal memuat data event platform',
                        message:
                            'Periksa koneksi backend lalu muat ulang halaman.',
                        onRetry: _reload,
                      );
                    }

                // Categorize events (FR-80)
                final now = DateTime.now();
                int pendingCount = 0;
                int activeCount = 0;
                int upcomingCount = 0;
                int completedCount = 0;
                int rejectedCount = 0;

                for (final evt in events) {
                  final status = evt['status']?.toString().toLowerCase() ?? '';
                  final start = evt['start_date_time'] != null
                      ? DateTime.tryParse(evt['start_date_time'] as String)
                      : null;
                  final end = evt['end_date_time'] != null
                      ? DateTime.tryParse(evt['end_date_time'] as String)
                      : null;

                  if (status == AppConstants.eventStatusPendingReview) {
                    pendingCount++;
                  } else if (status == AppConstants.eventStatusPublished ||
                      status == AppConstants.eventStatusApproved) {
                    if (start != null && end != null) {
                      if (now.isAfter(start) && now.isBefore(end)) {
                        activeCount++;
                      } else if (now.isBefore(start)) {
                        upcomingCount++;
                      } else {
                        completedCount++;
                      }
                    } else {
                      activeCount++;
                    }
                  } else if (status == AppConstants.eventStatusCompleted) {
                    completedCount++;
                  } else if (status == AppConstants.eventStatusRejected ||
                      status == AppConstants.eventStatusSuspended) {
                    rejectedCount++;
                  }
                }

                // Event yang tidak termasuk kategori di atas (mis. draft).
                final otherCount = events.length -
                    pendingCount -
                    activeCount -
                    upcomingCount -
                    completedCount -
                    rejectedCount;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pending Review Alert Banner (if any)
                    if (pendingCount > 0)
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.softAmberBg.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(
                            AdminSurface.cardRadius,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.warningColor.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.approval,
                                color: AppTheme.warningColor,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '$pendingCount Event Menunggu Moderasi',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.offBlack,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Penyelenggara menunggu persetujuan agar '
                                    'event dapat tayang.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: AppTheme.slateGray,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.warningColor,
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: () => Navigator.pushNamed(
                                      context,
                                      AppRoutes.adminEventModeration,
                                    ),
                                    icon: const Icon(Icons.arrow_forward, size: 16),
                                    label: const Text('Tinjau'),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                    // SECTION 1: METRIK OPERASIONAL EVENT (FR-80)
                    const AdminSectionHeader(title: 'Operasional Event Platform'),
                    const SizedBox(height: 12),
                    AdminStatGrid(
                      tiles: <Widget>[
                        AdminStatTile(
                          label: 'Total Event',
                          value: '${events.length}',
                          icon: Icons.event,
                          color: AppTheme.primaryColor,
                          isLoading: isLoading,
                        ),
                        AdminStatTile(
                          label: 'Event Aktif (Sedang Berjalan)',
                          value: '$activeCount',
                          icon: Icons.play_circle_outline,
                          color: AppTheme.successColor,
                          isLoading: isLoading,
                        ),
                        AdminStatTile(
                          label: 'Event Mendatang',
                          value: '$upcomingCount',
                          icon: Icons.upcoming_outlined,
                          color: AppTheme.primaryDarkColor,
                          isLoading: isLoading,
                        ),
                        AdminStatTile(
                          label: 'Menunggu Moderasi',
                          value: '$pendingCount',
                          icon: Icons.hourglass_top,
                          color: AppTheme.warningColor,
                          isLoading: isLoading,
                        ),
                        AdminStatTile(
                          label: 'Event Selesai',
                          value: '$completedCount',
                          icon: Icons.check_circle_outline,
                          color: AppTheme.slateGray,
                          isLoading: isLoading,
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // SECTION 2: PENGGUNA & TRANSAKSI (FR-81, FR-82)
                    const AdminSectionHeader(
                      title: 'Pengguna & Transaksi Pesanan',
                    ),
                    const SizedBox(height: 12),
                    AdminStatGrid(
                      tiles: <Widget>[
                        AdminStatTile(
                          label: 'Total Organizer',
                          value: '${_summary.totalOrganizers}',
                          icon: Icons.business,
                          color: AppTheme.successColor,
                        ),
                        AdminStatTile(
                          label: 'Total Peserta',
                          value: '${_summary.totalParticipants}',
                          icon: Icons.people_outline,
                          color: AppTheme.primaryColor,
                        ),
                        AdminStatTile(
                          label: 'Total Order Pesanan',
                          value: '${_summary.totalOrders}',
                          icon: Icons.shopping_bag_outlined,
                          color: AppTheme.primaryDarkColor,
                        ),
                        AdminStatTile(
                          label: 'Tiket Diterbitkan',
                          value: '${_summary.totalTicketsIssued}',
                          icon: Icons.confirmation_number_outlined,
                          color: AppTheme.offBlack,
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // SECTION 3: PENDAPATAN & KEUANGAN PLATFORM (FR-83, FR-90, FR-93)
                    const AdminSectionHeader(
                      title: 'Keuangan & Pendapatan Platform',
                      subtitle:
                          'Sesuai FR-90: penjualan tiket kotor dipisahkan '
                          'secara tegas dari pendapatan riil platform.',
                    ),
                    const SizedBox(height: 12),
                    AdminCard(
                      child: Column(
                        children: <Widget>[
                          // Total Platform Revenue Highlight
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const Text(
                                      'TOTAL PENDAPATAN PLATFORM',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                        color: AppTheme.successColor,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatCurrency(
                                        _summary.revenue.totalPlatformRevenue,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                        color: AppTheme.offBlack,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppTheme.softGreenBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet,
                                  color: AppTheme.successColor,
                                  size: 22,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 24),
                          // Breakdown Rows (FR-93)
                          _buildRevenueRow(
                            'Penjualan Tiket Kotor (Gross Sales)',
                            _formatCurrency(_summary.revenue.grossTicketSales),
                            isSubtitle: true,
                            note: 'Nilai transaksi keseluruhan peserta',
                          ),
                          const SizedBox(height: 8),
                          _buildRevenueRow(
                            'Komisi Tiket Platform (5% Snapshot)',
                            _formatCurrency(
                              _summary.revenue.ticketCommissionRevenue,
                            ),
                            color: AppTheme.primaryColor,
                          ),
                          const SizedBox(height: 8),
                          _buildRevenueRow(
                            'Pendapatan Paket Layanan Organizer',
                            _formatCurrency(_summary.revenue.packageRevenue),
                            color: AppTheme.successColor,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // SECTION 4: VISUALISASI PERKEMBANGAN PLATFORM (FR-85)
                    const AdminSectionHeader(
                      title: 'Grafik Perkembangan & Distribusi',
                    ),
                    const SizedBox(height: 12),
                    _buildVisualChartCard(
                      published: activeCount,
                      upcoming: upcomingCount,
                      pending: pendingCount,
                      rejected: rejectedCount,
                      other: otherCount + completedCount,
                    ),

                    const SizedBox(height: 20),

                    // SECTION 5: MODUL UTAMA OPERASIONAL
                    const AdminSectionHeader(
                      title: 'Navigasi Modul Operasional',
                    ),
                    const SizedBox(height: 12),
                    _buildModuleTile(
                      icon: Icons.manage_accounts,
                      title: 'Pengelolaan akun',
                      subtitle:
                          'Kelola akun Organizer, Participant, status penangguhan.',
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.adminAccounts,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildModuleTile(
                      icon: Icons.approval,
                      title: 'Moderasi & Semua Event Platform',
                      subtitle:
                          'Setujui, tolak, minta revisi, atau tangguhkan event.',
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.adminEventModeration,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildModuleTile(
                      icon: Icons.support_agent,
                      title: 'Admin Support Center',
                      subtitle:
                          'Tangani tiket keluhan, catatan internal, dan balasan.',
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.adminReports,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );

    if (widget.embedded) return content;
    return AdminShell(
      brandHeader: true,
      actions: _buildAppBarActions(context),
      child: content,
    );
  }

  /// Satu pintasan modul pada Dashboard memakai permukaan kartu standar.
  Widget _buildModuleTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return AdminCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 4,
        ),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppTheme.softTerracottaBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: AppTheme.primaryColor),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: AppTheme.offBlack,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            fontSize: 12,
            height: 1.35,
            color: AppTheme.slateGray,
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right,
          size: 20,
          color: AppTheme.slateGray,
        ),
      ),
    );
  }

  Widget _buildRevenueRow(String label, String value, {bool isSubtitle = false, String? note, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  fontWeight: isSubtitle ? FontWeight.w500 : FontWeight.w600,
                  color: isSubtitle ? AppTheme.slateGray : AppTheme.offBlack,
                ),
              ),
              if (note != null)
                Text(
                  note,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppTheme.ashGray,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: color ?? AppTheme.offBlack,
          ),
        ),
      ],
    );
  }

  /// Grafik distribusi status & tren penjualan.
  ///
  /// Semua angka berasal dari database: distribusi dihitung dari daftar event
  /// (`GET /api/events`) dan tren mingguan dari `trends` pada
  /// `GET /api/admin/overview`. Tidak ada bar/contoh hardcoded.
  Widget _buildVisualChartCard({
    required int published,
    required int upcoming,
    required int pending,
    required int rejected,
    required int other,
  }) {
    final distributionTotal =
        published + upcoming + pending + rejected + other;
    final trends = _summary.trends.reversed.toList(growable: false);
    final maxGross = trends.isEmpty
        ? 0.0
        : trends
            .map((trend) => trend.gross)
            .reduce((a, b) => a > b ? a : b);

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Distribusi Status Event Platform',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppTheme.offBlack,
            ),
          ),
          const SizedBox(height: 12),
          if (distributionTotal == 0)
            const Text(
              'Belum ada event pada database.',
              style: TextStyle(fontSize: 12, color: AppTheme.slateGray),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Row(
                children: <Widget>[
                  if (published > 0)
                    Expanded(
                      flex: published,
                      child: Container(
                        height: 12,
                        color: AppTheme.successColor,
                      ),
                    ),
                  if (upcoming > 0)
                    Expanded(
                      flex: upcoming,
                      child: Container(
                        height: 12,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  if (pending > 0)
                    Expanded(
                      flex: pending,
                      child: Container(
                        height: 12,
                        color: AppTheme.warningColor,
                      ),
                    ),
                  if (rejected > 0)
                    Expanded(
                      flex: rejected,
                      child: Container(
                        height: 12,
                        color: AppTheme.errorColor,
                      ),
                    ),
                  if (other > 0)
                    Expanded(
                      flex: other,
                      child: Container(
                        height: 12,
                        color: AppTheme.ashGray,
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: <Widget>[
              _buildLegendItem('Tayang ($published)', AppTheme.successColor),
              _buildLegendItem('Mendatang ($upcoming)', AppTheme.primaryColor),
              _buildLegendItem(
                'Menunggu Moderasi ($pending)',
                AppTheme.warningColor,
              ),
              _buildLegendItem('Ditolak ($rejected)', AppTheme.errorColor),
              _buildLegendItem('Lainnya ($other)', AppTheme.ashGray),
            ],
          ),
          const Divider(height: 24),
          const Text(
            'Tren Pertumbuhan Penjualan & Pendapatan',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppTheme.offBlack,
            ),
          ),
          const SizedBox(height: 12),
          if (trends.isEmpty)
            const Text(
              'Belum ada transaksi terekam pada database.',
              style: TextStyle(fontSize: 12, color: AppTheme.slateGray),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: trends
                  .map(
                    (trend) => _buildBarCol(
                      trend.weekStart == null
                          ? '-'
                          : '${trend.weekStart!.day}/${trend.weekStart!.month}',
                      maxGross <= 0 ? 0.05 : trend.gross / maxGross,
                      _formatCompactCurrency(trend.gross),
                    ),
                  )
                  .toList(growable: false),
            ),
        ],
      ),
    );
  }

  /// Format singkat untuk label grafik (Rp 1,5 jt / Rp 250 rb).
  String _formatCompactCurrency(double amount) {
    if (amount >= 1000000000) {
      return 'Rp ${(amount / 1000000000).toStringAsFixed(1)} M';
    }
    if (amount >= 1000000) {
      return 'Rp ${(amount / 1000000).toStringAsFixed(1)} jt';
    }
    if (amount >= 1000) {
      return 'Rp ${(amount / 1000).toStringAsFixed(0)} rb';
    }
    return _formatCurrency(amount);
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _buildBarCol(String label, double fillPct, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Container(
          width: 28,
          height: 60 * fillPct,
          decoration: const BoxDecoration(
            color: Color(0xFFC94426),
            borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}

