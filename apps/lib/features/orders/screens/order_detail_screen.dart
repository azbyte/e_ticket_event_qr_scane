import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as app_date;
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../providers/order_provider.dart';
import '../../payments/screens/payment_screen.dart';
import '../../tickets/screens/ticket_list_screen.dart';

/// Order detail screen — PRD section 7.3 B.
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({super.key, this.orderId});

  final String? orderId;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  final OrderProvider _orderProvider = OrderProvider.instance;
  late String _effectiveOrderId;

  @override
  void initState() {
    super.initState();
    _effectiveOrderId = widget.orderId ?? 'ORD-20261020-001';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final routeArg = ModalRoute.of(context)?.settings.arguments;
      if (routeArg is String && routeArg.isNotEmpty) {
        _effectiveOrderId = routeArg;
      }
      _orderProvider.loadOrder(_effectiveOrderId);
    });
  }

  String _formatCurrency(double amount) {
    final str = amount.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $str';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pesanan')),
      body: ListenableBuilder(
        listenable: _orderProvider,
        builder: (context, _) {
          if (_orderProvider.isLoading) {
            return const _OrderDetailSkeleton();
          }

          final order = _orderProvider.selectedOrder;
          if (order == null) {
            return Center(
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
                    const Text('Pesanan tidak ditemukan.'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () =>
                          _orderProvider.loadOrder(_effectiveOrderId),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final isPaid = order.status == AppConstants.orderStatusPaid;
          final isPending =
              order.status == AppConstants.orderStatusPendingPayment;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Status Header Box
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isPaid
                        ? Colors.green.shade50
                        : isPending
                        ? Colors.amber.shade50
                        : AppTheme.neutralSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isPaid
                          ? Colors.green.shade200
                          : isPending
                          ? Colors.amber.shade300
                          : AppTheme.warmLightGray,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isPaid
                            ? Icons.check_circle
                            : isPending
                            ? Icons.access_time_filled
                            : Icons.info,
                        color: isPaid
                            ? Colors.green
                            : isPending
                            ? Colors.amber.shade800
                            : AppTheme.neutralStrong,
                        size: 30,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isPaid
                                  ? 'Pesanan Lunas'
                                  : isPending
                                  ? 'Menunggu Pembayaran'
                                  : 'Status: ${order.status.toUpperCase()}',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: AppTheme.fontSizeBodyLarge,
                                color: isPaid
                                    ? Colors.green.shade900
                                    : isPending
                                    ? Colors.amber.shade900
                                    : AppTheme.neutralDeep,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Nomor Pesanan: ${order.id}',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeCaption,
                                color: AppTheme.neutralStrong,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Event Info Section
                const Text(
                  'Informasi Acara',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: AppTheme.fontSizeBodyLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.pureWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.warmLightGray),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.eventTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBodyLarge,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 14,
                            color: AppTheme.slateGray,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Dibuat: ${app_date.DateUtils.formatDateTime(order.createdAt)}',
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeCaption,
                              color: AppTheme.slateGray,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Purchased Items Breakdown
                const Text(
                  'Rincian Tiket',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: AppTheme.fontSizeBodyLarge,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.pureWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.warmLightGray),
                  ),
                  child: Column(
                    children: [
                      ...order.items.map((item) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppTheme.softTerracottaBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  Icons.confirmation_number_outlined,
                                  color: AppTheme.primaryColor,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.ticketTypeName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: AppTheme.fontSizeBody,
                                      ),
                                    ),
                                    Text(
                                      '${item.quantity} x ${_formatCurrency(item.unitPrice)}',
                                      style: TextStyle(
                                        fontSize: AppTheme.fontSizeCaption,
                                        color: AppTheme.slateGray,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                _formatCurrency(item.subtotal),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: AppTheme.fontSizeBody,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const Divider(height: 24),
                      _buildSummaryRow(
                        'Subtotal Tiket',
                        _formatCurrency(order.totalAmount),
                      ),
                      const SizedBox(height: 6),
                      _buildSummaryRow(
                        'Biaya Admin (10%)',
                        _formatCurrency(order.serviceFee),
                      ),
                      const Divider(height: 20),
                      _buildSummaryRow(
                        'Total Biaya',
                        _formatCurrency(order.grandTotal),
                        isBold: true,
                        fontSize: AppTheme.fontSizeBodyLarge,
                        color: AppTheme.primaryColor,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Action Buttons
                if (isPending) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PaymentScreen(orderId: order.id),
                          ),
                        );
                      },
                      icon: const Icon(Icons.payment),
                      label: const Text(
                        'Lanjutkan ke Pembayaran',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBodyLarge,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber.shade700,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ] else if (isPaid) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const TicketListScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.qr_code_2),
                      label: const Text(
                        'Lihat E-Ticket & QR Code',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBodyLarge,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryRow(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 13,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: AppTheme.slateGray, fontSize: fontSize),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.w700 : FontWeight.normal,
            fontSize: fontSize,
            color: color ?? AppTheme.offBlack,
          ),
        ),
      ],
    );
  }

}

/// Kerangka detail pesanan: kotak status, rincian pesanan, daftar tiket, dan
/// ringkasan pembayaran — mengikuti `SingleChildScrollView` berpading 20 pada
/// konten asli.
class _OrderDetailSkeleton extends StatelessWidget {
  const _OrderDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat detail pesanan',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          SkeletonCard(
            radius: 14,
            child: Row(
              children: <Widget>[
                const SkeletonCircle(diameter: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const <Widget>[
                      SkeletonLine(height: 14, widthFactor: 0.45),
                      SizedBox(height: 8),
                      SkeletonLine(height: 11, widthFactor: 0.8),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonLine(width: 132, height: 16),
                SizedBox(height: 18),
                _SkeletonKeyValueRow(),
                SizedBox(height: 12),
                _SkeletonKeyValueRow(),
                SizedBox(height: 12),
                _SkeletonKeyValueRow(),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonLine(width: 104, height: 16),
                SizedBox(height: 16),
                SkeletonListTile(showTrailing: false, padding: EdgeInsets.zero),
                SkeletonListTile(showTrailing: false, padding: EdgeInsets.zero),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonLine(width: 92, height: 16),
                SizedBox(height: 18),
                _SkeletonKeyValueRow(),
                SizedBox(height: 12),
                _SkeletonKeyValueRow(),
                SizedBox(height: 14),
                Divider(height: 1),
                SizedBox(height: 14),
                _SkeletonKeyValueRow(valueWidth: 96, bold: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris "label — nilai" pada ringkasan pesanan.
class _SkeletonKeyValueRow extends StatelessWidget {
  const _SkeletonKeyValueRow({this.valueWidth = 72, this.bold = false});

  final double valueWidth;
  final bool bold;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: <Widget>[
      const SkeletonLine(width: 96, height: 11),
      SkeletonLine(width: valueWidth, height: bold ? 16 : 11),
    ],
  );
}