/// Platform transaction and revenue monitoring screen (PRD Section 6.7, FR-89 s.d. FR-93).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/admin/admin_transaction_revenue_model.dart';
import '../../../services/admin/admin_revenue_service.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class TransactionRevenueScreen extends StatefulWidget {
  const TransactionRevenueScreen({super.key});

  @override
  State<TransactionRevenueScreen> createState() =>
      _TransactionRevenueScreenState();
}

class _TransactionRevenueScreenState extends State<TransactionRevenueScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final AdminRevenueService _revenueService = AdminRevenueService.instance;

  AdminRevenueSummary? _summary;
  List<AdminTicketTransactionModel> _ticketTrxs = [];
  List<AdminPackageTransactionModel> _packageTrxs = [];
  bool _isLoading = true;
  String _selectedPeriod = 'all';

  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAllData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    try {
      final summary = await _revenueService.getRevenueSummary(
        period: _selectedPeriod,
      );
      final tickets = await _revenueService.getTicketTransactions(
        searchQuery: _searchCtrl.text.trim(),
      );
      final packages = await _revenueService.getPackageTransactions(
        searchQuery: _searchCtrl.text.trim(),
      );

      if (mounted) {
        setState(() {
          _summary = summary;
          _ticketTrxs = tickets;
          _packageTrxs = packages;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatRp(double val) {
    return 'Rp ${val.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}';
  }

  String _formatDate(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: Column(
            children: <Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  gutter == 16 ? 8 : 16,
                  gutter,
                  4,
                ),
                child: const AdminPageHeader(
                  title: 'Transaksi & Pendapatan Platform',
                  subtitle:
                      'Pendapatan riil platform dipisahkan dari penjualan tiket '
                      'kotor Organizer (FR-90, FR-93).',
                ),
              ),
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const <Widget>[
                  Tab(icon: Icon(Icons.analytics_outlined), text: 'Pendapatan'),
                  Tab(
                    icon: Icon(Icons.confirmation_number_outlined),
                    text: 'Transaksi Tiket',
                  ),
                  Tab(
                    icon: Icon(Icons.receipt_outlined),
                    text: 'Pembayaran Paket',
                  ),
                ],
              ),
              Expanded(
                child: _isLoading
                    ? const AdminLoadingView(
                        message: 'Memuat transaksi & pendapatan...',
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: <Widget>[
                          _buildRevenueSummaryTab(gutter),
                          _buildTicketTransactionsTab(gutter),
                          _buildPackageTransactionsTab(gutter),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );

    return AdminShell(child: content);
  }

  // TAB 1: REVENUE SUMMARY (FR-90, FR-93)
  Widget _buildRevenueSummaryTab(double gutter) {
    final s = _summary;
    if (s == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Period Selector
          AdminCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.date_range_outlined,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Periode Analisis',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeLabel,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.offBlack,
                    ),
                  ),
                ),
                AdminDropdownField<String>(
                  value: _selectedPeriod,
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem(value: 'all', child: Text('Semua Waktu')),
                    DropdownMenuItem(value: 'today', child: Text('Hari Ini')),
                    DropdownMenuItem(
                      value: 'this_week',
                      child: Text('Minggu Ini'),
                    ),
                    DropdownMenuItem(
                      value: 'this_month',
                      child: Text('Bulan Ini'),
                    ),
                    DropdownMenuItem(
                      value: 'this_year',
                      child: Text('Tahun Ini'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _selectedPeriod = val);
                    _loadAllData();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Total Platform Revenue Main Banner (FR-90)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppTheme.brandGradient,
              borderRadius: BorderRadius.circular(AdminSurface.cardRadius),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.18),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'Total Pendapatan Bersih Platform',
                        style: TextStyle(
                          color: AppTheme.pureWhite,
                          fontSize: AppTheme.fontSizeLabel,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.pureWhite.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Komisi + Paket',
                        style: TextStyle(
                          color: AppTheme.pureWhite,
                          fontSize: AppTheme.fontSizeCaption,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _formatRp(s.totalPlatformRevenue),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.pureWhite,
                    fontSize: AppTheme.fontSizeDisplayMedium,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Akumulasi dari ${s.totalTicketOrders} order tiket berbayar '
                  'dan ${s.totalPackageInvoices} faktur langganan organizer.',
                  style: TextStyle(
                    color: AppTheme.pureWhite.withValues(alpha: 0.9),
                    fontSize: AppTheme.fontSizeCaption,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Segregated Metric Grid (FR-90, FR-93)
          Row(
            children: <Widget>[
              Expanded(
                child: _buildMetricCard(
                  title: 'Komisi Tiket Platform',
                  subtitle: '5% snapshot per order',
                  amount: _formatRp(s.ticketCommissionRevenue),
                  color: AppTheme.primaryColor,
                  icon: Icons.percent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  title: 'Pendapatan Paket Layanan',
                  subtitle: 'Langganan bulanan/tahunan',
                  amount: _formatRp(s.packageRevenue),
                  color: AppTheme.successColor,
                  icon: Icons.card_membership,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Gross Ticket Sales (Segregated & explicitly identified as organizer gross)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.softAmberBg.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(AdminSurface.cardRadius),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.warningColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.account_balance_wallet,
                    size: 20,
                    color: AppTheme.warningColor,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Total Penjualan Kotor Tiket (Gross Sales)',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.offBlack,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatRp(s.grossTicketSales),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeSectionHeading,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          color: AppTheme.offBlack,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Hak bersih Organizer setelah dikurangi komisi platform. '
                        'Gross sales BUKAN pendapatan platform.',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          height: 1.35,
                          color: AppTheme.slateGray,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String subtitle,
    required String amount,
    required Color color,
    required IconData icon,
  }) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              height: 1.3,
              color: AppTheme.slateGray,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            amount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTheme.fontSizeCardHeading,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.ashGray,
            ),
          ),
        ],
      ),
    );
  }

  // TAB 2: TICKET TRANSACTIONS (FR-89, FR-91)
  Widget _buildTicketTransactionsTab(double gutter) {
    return Column(
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 10),
          child: AdminSearchField(
            controller: _searchCtrl,
            hintText: 'Cari order, event, pembeli, organizer...',
            onSubmitted: (_) => _loadAllData(),
            onClear: _loadAllData,
          ),
        ),
        Expanded(
          child: _ticketTrxs.isEmpty
              ? const AdminEmptyView(
                  icon: Icons.receipt_long_outlined,
                  title: 'Tidak ada riwayat transaksi tiket',
                  message: 'Transaksi tampil setelah ada penjualan tiket.',
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 32),
                  itemCount: _ticketTrxs.length,
                  itemBuilder: (context, index) =>
                      _buildTicketTrxCard(_ticketTrxs[index]),
                ),
        ),
      ],
    );
  }

  /// Satu kartu transaksi tiket.
  Widget _buildTicketTrxCard(AdminTicketTransactionModel t) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Order: ${t.orderId}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: AppTheme.fontSizeBody,
                    color: AppTheme.offBlack,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildTrxBadge(t.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t.eventTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.primaryColor,
              fontWeight: FontWeight.w600,
              fontSize: AppTheme.fontSizeLabel,
              height: 1.3,
            ),
          ),
          Text(
            'Penyelenggara: ${t.organizerName} • Pembeli: ${t.customerName}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.slateGray,
              fontSize: AppTheme.fontSizeCaption,
              height: 1.3,
            ),
          ),
          const Divider(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Gross Penjualan',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: AppTheme.ashGray,
                      ),
                    ),
                    Text(
                      _formatRp(t.grossAmount),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.offBlack,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Komisi '
                      '(${(t.commissionRateSnapshot * 100).toInt()}%)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: AppTheme.slateGray,
                      ),
                    ),
                    Text(
                      _formatRp(t.commissionAmount),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    const Text(
                      'Bersih Organizer',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: AppTheme.ashGray,
                      ),
                    ),
                    Text(
                      _formatRp(t.netOrganizerAmount),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.offBlack,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${t.paymentMethod} • ${_formatDate(t.createdAt)}',
            style: const TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.ashGray,
            ),
          ),
        ],
      ),
    );
  }

  // TAB 3: PACKAGE SUBSCRIPTION TRANSACTIONS (FR-89, FR-93)
  Widget _buildPackageTransactionsTab(double gutter) {
    return _packageTrxs.isEmpty
        ? const AdminEmptyView(
            icon: Icons.receipt_outlined,
            title: 'Tidak ada riwayat pembayaran paket',
            message: 'Faktur langganan organizer akan tampil di sini.',
          )
        : ListView.builder(
            padding: EdgeInsets.fromLTRB(gutter, 12, gutter, 32),
            itemCount: _packageTrxs.length,
            itemBuilder: (context, index) =>
                _buildPackageTrxCard(_packageTrxs[index]),
          );
  }

  /// Satu kartu pembayaran paket langganan.
  Widget _buildPackageTrxCard(AdminPackageTransactionModel p) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.softTerracottaBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.receipt_long,
              size: 20,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        p.planName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBody,
                          color: AppTheme.offBlack,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatRp(p.amount),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTheme.fontSizeBody,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  p.invoiceNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.slateGray,
                  ),
                ),
                Text(
                  '${p.organizerName} • ${p.paymentMethod} • '
                  '${_formatDate(p.createdAt)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    height: 1.3,
                    color: AppTheme.slateGray,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _buildTrxBadge(p.status),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrxBadge(String status) {
    final AdminTone tone;
    if (status == 'PENDING') {
      tone = AdminTone.warning;
    } else if (status == 'REFUNDED' || status == 'FAILED') {
      tone = AdminTone.danger;
    } else {
      tone = AdminTone.success;
    }
    return AdminStatusChip(label: status, tone: tone, dense: true);
  }
}
