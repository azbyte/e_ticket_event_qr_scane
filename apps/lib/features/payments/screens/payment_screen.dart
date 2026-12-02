import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as app_date;
import '../../../core/widgets/responsive_layout.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../providers/order_provider.dart';
import '../../../providers/payment_provider.dart';
import '../../../providers/ticket_provider.dart';
import 'payment_status_screen.dart';

/// Payment screen — simulated Virtual Account (PRD sections 4.7, 7.2 E).
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    this.orderId,
    this.eventId,
    this.paymentProvider,
  });

  final String? orderId;

  /// Event pemilik pesanan; dipakai untuk mengarahkan peserta kembali ke
  /// halaman pendaftaran setelah pembayaran berhasil.
  final String? eventId;

  /// Dapat diganti pada test; default memakai provider aplikasi.
  final PaymentProvider? paymentProvider;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late final PaymentProvider _paymentProvider =
      widget.paymentProvider ?? PaymentProvider.instance;
  late String _effectiveOrderId;

  @override
  void initState() {
    super.initState();
    _effectiveOrderId =
        widget.orderId ?? (AppConfig.mockMode ? 'ORD-20261028-002' : '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final routeArg = ModalRoute.of(context)?.settings.arguments;
      if (routeArg is String && routeArg.isNotEmpty) {
        _effectiveOrderId = routeArg;
      }
      if (_effectiveOrderId.isNotEmpty) {
        _paymentProvider.loadPayment(_effectiveOrderId);
      }
    });
  }

  String _formatCurrency(double amount) {
    final str = amount.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $str';
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label berhasil disalin ke clipboard!'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleSimulation({required bool success}) async {
    final payment = _paymentProvider.payment;
    final va = payment?.virtualAccountNumber ?? '';

    final result = await _paymentProvider.simulatePayment(
      orderId: _effectiveOrderId,
      virtualAccountNumber: va,
      simulateSuccess: success,
    );
    if (_paymentProvider.error != null) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_paymentProvider.error!)));
      }
      return;
    }

    // Refresh order and ticket list state
    await OrderProvider.instance.loadOrder(_effectiveOrderId);
    await TicketProvider.instance.loadTickets(
      query: {'order_id': _effectiveOrderId},
    );

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PaymentStatusScreen(
          orderId: _effectiveOrderId,
          eventId: _resolveEventId(),
          isSuccess: result,
          payment: _paymentProvider.payment,
          emailDelivery: _paymentProvider.emailDelivery,
        ),
      ),
    );
  }

  /// Event pemilik pesanan untuk tujuan kembali setelah pembayaran berhasil.
  ///
  /// Diutamakan nilai yang diteruskan alur pendaftaran; bila tidak ada (mis.
  /// layar dibuka langsung dari ID pesanan) dipakai `event_id` pesanan yang
  /// baru dimuat. String kosong berarti tujuan belum dapat ditentukan.
  String? _resolveEventId() {
    final explicit = widget.eventId?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    final fromOrder =
        OrderProvider.instance.selectedOrder?.eventId.trim() ?? '';
    return fromOrder.isEmpty ? null : fromOrder;
  }

  /// Menyusun nilai (mis. nomor VA) beserta tombol salin.
  ///
  /// Pada layar sempit tombol turun ke baris berikutnya agar nilai panjang
  /// tidak terpotong atau mendorong tombol keluar layar.
  Widget _valueWithAction({required Widget value, required Widget action}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                value,
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: action),
              ],
            );
          }
          return Row(
            children: <Widget>[
              Expanded(child: value),
              const SizedBox(width: 8),
              action,
            ],
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran Virtual Account')),
      body: ListenableBuilder(
        listenable: _paymentProvider,
        builder: (context, _) {
          if (_paymentProvider.isLoading) {
            return const _PaymentSkeleton();
          }

          final payment = _paymentProvider.payment;
          if (payment == null) {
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
                    const Text('Data pembayaran tidak ditemukan.'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _effectiveOrderId.isEmpty
                          ? null
                          : () =>
                                _paymentProvider.loadPayment(_effectiveOrderId),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            );
          }

          final isPaid = payment.status == AppConstants.paymentStatusPaid;
          final isPending = payment.status == AppConstants.paymentStatusPending;
          final isFailed = payment.status == AppConstants.paymentStatusFailed;
          final isExpired = payment.status == AppConstants.paymentStatusExpired;
          final isCancelled =
              payment.status == AppConstants.paymentStatusCancelled;
          final vaNumber = payment.virtualAccountNumber;
          final bankName = payment.vaBank ?? 'VA Simulasi';
          final statusTitle = isPaid
              ? 'Pembayaran Berhasil'
              : isPending
              ? 'Menunggu Pembayaran'
              : isExpired
              ? 'Pembayaran Kedaluwarsa'
              : isCancelled
              ? 'Pembayaran Dibatalkan'
              : 'Pembayaran Gagal';
          final statusDescription = isPaid
              ? 'Tiket Anda telah diterbitkan.'
              : isPending
              ? 'Batas waktu: ${app_date.DateUtils.formatDateTime(payment.expiredAt ?? DateTime.now().add(const Duration(hours: 24)))}'
              : isExpired
              ? 'Batas waktu pembayaran sudah lewat. Silakan buat pesanan baru '
                    'dari halaman event.'
              : isCancelled
              ? 'Pembayaran untuk pesanan ini dibatalkan.'
              : 'Simulasi pembayaran gagal. Anda dapat mencoba lagi selama '
                    'pesanan belum kedaluwarsa.';
          final statusColor = isPaid
              ? Colors.green
              : isPending
              ? Colors.amber.shade800
              : Colors.red.shade700;

          return ResponsivePage(
            child: SingleChildScrollView(
              padding: ResponsiveLayout.pagePadding(context, bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Status Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isPaid
                              ? Icons.check_circle
                              : isPending
                              ? Icons.access_time_filled
                              : Icons.error_outline,
                          color: statusColor,
                          size: 32,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                statusTitle,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: AppTheme.fontSizeBodyLarge,
                                  color: statusColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                statusDescription,
                                style: TextStyle(
                                  fontSize: AppTheme.fontSizeCaption,
                                  color: statusColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Virtual Account Card (hanya relevan saat masih pending)
                  if (isPending && vaNumber != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppTheme.pureWhite,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.shadowBase.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(color: AppTheme.subtleGray),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              // Nama bank dibiarkan menyusut (dengan elipsis)
                              // agar badge tidak terdorong keluar kartu pada
                              // layar sempit.
                              Expanded(
                                child: Text(
                                  bankName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: AppTheme.fontSizeBodyLarge,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.softTerracottaBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'SIMULASI',
                                  style: TextStyle(
                                    color: AppTheme.primaryColor,
                                    fontSize: AppTheme.fontSizeCaption,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 28),

                          // VA Number Row
                          Text(
                            'Nomor Virtual Account',
                            style: TextStyle(
                              color: AppTheme.slateGray,
                              fontSize: AppTheme.fontSizeCaption,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _valueWithAction(
                            value: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                vaNumber,
                                style: const TextStyle(
                                  fontSize: AppTheme.fontSizeSectionHeading,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            action: OutlinedButton.icon(
                              onPressed: () => _copyToClipboard(
                                vaNumber,
                                'Nomor Virtual Account',
                              ),
                              icon: const Icon(Icons.copy, size: 16),
                              label: const Text('Salin'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Amount to Pay Row
                          Text(
                            'Total Pembayaran',
                            style: TextStyle(
                              color: AppTheme.slateGray,
                              fontSize: AppTheme.fontSizeCaption,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _valueWithAction(
                            value: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _formatCurrency(payment.amount),
                                style: TextStyle(
                                  fontSize: AppTheme.fontSizePageTitle,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                            action: OutlinedButton.icon(
                              onPressed: () => _copyToClipboard(
                                payment.amount.toInt().toString(),
                                'Nominal pembayaran',
                              ),
                              icon: const Icon(Icons.copy, size: 16),
                              label: const Text('Salin'),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'ID Pesanan: ${payment.orderId}',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: AppTheme.fontSizeCaption,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Payment Instructions
                    const Text(
                      'Petunjuk Pembayaran (Simulasi)',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTheme.fontSizeBodyLarge,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ExpansionTile(
                      leading: const Icon(Icons.phone_android),
                      title: const Text('Mobile Banking'),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            '1. Buka aplikasi m-Banking Anda.\n'
                            '2. Pilih menu Transfer > Virtual Account.\n'
                            '3. Masukkan nomor VA: $vaNumber\n'
                            '4. Periksa nominal: ${_formatCurrency(payment.amount)}\n'
                            '5. Konfirmasi pembayaran dan simpan bukti transfer.',
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeLabel,
                              height: 1.5,
                              color: AppTheme.neutralDeep,
                            ),
                          ),
                        ),
                      ],
                    ),
                    ExpansionTile(
                      leading: const Icon(Icons.local_atm),
                      title: const Text('ATM Transfer'),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            '1. Masukkan kartu ATM dan PIN.\n'
                            '2. Pilih menu Transaksi Lainnya > Transfer > Virtual Account.\n'
                            '3. Masukkan nomor Virtual Account: $vaNumber\n'
                            '4. Tagihan akan otomatis lunas.',
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeLabel,
                              height: 1.5,
                              color: AppTheme.neutralDeep,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 32),

                  // Tombol aksi. Dibatasi lebarnya di desktop agar tidak memanjang
                  // mengikuti lebar kartu, dan tetap penuh di ponsel.
                  ResponsiveActions(
                    children: <Widget>[
                      if (isPending) ...[
                        SizedBox(
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: () => _handleSimulation(success: true),
                            icon: const Icon(Icons.check_circle_outline),
                            label: const Text(
                              'Simulasikan Pembayaran Berhasil',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: AppTheme.fontSizeButton,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green.shade600,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => _handleSimulation(success: false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Simulasikan Pembayaran Gagal / Dibatalkan',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ] else if (isPaid) ...[
                        // Pembayaran sudah lunas: tiket hanya dikirim lewat email,
                        // jadi tombol mengarah ke status (bukan halaman tiket).
                        SizedBox(
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => PaymentStatusScreen(
                                    orderId: _effectiveOrderId,
                                    eventId: _resolveEventId(),
                                    isSuccess: true,
                                    payment: payment,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.receipt_long_outlined),
                            label: const Text('Lihat Status Pembayaran'),
                            style: ElevatedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        // Status FAILED / EXPIRED / CANCELLED: tidak ada VA aktif.
                        if (isFailed)
                          SizedBox(
                            height: 52,
                            child: ElevatedButton.icon(
                              key: const Key('payment-retry-button'),
                              onPressed: () => _handleSimulation(success: true),
                              icon: const Icon(Icons.refresh),
                              label: const Text(
                                'Coba Simulasi Pembayaran Lagi',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            child: const Text('Tutup'),
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Kerangka halaman pembayaran: kartu status, kartu nomor Virtual Account,
/// instruksi pembayaran, dan tombol aksi — mengikuti padding 20 konten asli.
class _PaymentSkeleton extends StatelessWidget {
  const _PaymentSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat pembayaran',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          SkeletonCard(
            radius: 14,
            child: Row(
              children: <Widget>[
                const SkeletonCircle(diameter: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const <Widget>[
                      SkeletonLine(height: 14, widthFactor: 0.5),
                      SizedBox(height: 8),
                      SkeletonLine(height: 11, widthFactor: 0.8),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SkeletonCard(
            padding: EdgeInsets.all(20),
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: SkeletonLine(width: 108, height: 16)),
                    SkeletonPill(width: 74, height: 20),
                  ],
                ),
                SizedBox(height: 20),
                SkeletonLine(width: 120, height: 11),
                SizedBox(height: 10),
                SkeletonBox(height: 44, width: double.infinity, radius: 10),
                SizedBox(height: 20),
                SkeletonLine(width: 96, height: 11),
                SizedBox(height: 10),
                SkeletonLine(width: 148, height: 16),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonLine(width: 136, height: 16),
                SizedBox(height: 16),
                SkeletonText(lines: 4, lastLineFactor: 0.55),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SkeletonBox(height: 48, width: double.infinity, radius: 12),
        ],
      ),
    );
  }
}

