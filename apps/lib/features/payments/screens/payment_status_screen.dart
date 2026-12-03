/// Pemberitahuan hasil pembayaran/pendaftaran (PRD sections 3.1 #8, 6.2).
///
/// Setelah pembayaran **berhasil**, peserta hanya melihat konfirmasi dan status
/// pengiriman email; halaman tiket tidak lagi ditampilkan karena e-ticket
/// dikirim ke email yang sudah dikonfirmasi. Halaman ini lalu mengarahkan
/// peserta kembali ke halaman pendaftaran event secara otomatis.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive_layout.dart';
import '../../../models/payment/email_delivery_model.dart';
import '../../../models/payment/payment_model.dart';
import '../../../routes/app_routes.dart';
import '../../events/screens/event_list_screen.dart';
import 'payment_screen.dart';

class PaymentStatusScreen extends StatefulWidget {
  const PaymentStatusScreen({
    super.key,
    this.orderId,
    this.eventId,
    this.isSuccess,
    this.payment,
    this.emailDelivery = const EmailDeliverySummary(),
    this.redirectDelay = const Duration(seconds: 5),
  });

  final String? orderId;

  /// Event tujuan setelah berhasil. Bila kosong, pengalihan otomatis dilewati
  /// dan peserta tetap dapat menutup halaman secara manual.
  final String? eventId;

  final bool? isSuccess;
  final PaymentModel? payment;

  /// Status pengiriman email e-ticket yang sebenarnya dari backend.
  final EmailDeliverySummary emailDelivery;

  /// Jeda sebelum pengalihan otomatis ke halaman pendaftaran event.
  final Duration redirectDelay;

  @override
  State<PaymentStatusScreen> createState() => _PaymentStatusScreenState();
}

class _PaymentStatusScreenState extends State<PaymentStatusScreen> {
  Timer? _countdownTimer;
  int _secondsLeft = 0;

  late final bool _success =
      widget.isSuccess ??
      (widget.payment?.status == AppConstants.paymentStatusPaid);

  String get _eventId => widget.eventId?.trim() ?? '';

  @override
  void initState() {
    super.initState();
    if (_success) _startAutoRedirect();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  /// Hitung mundur lalu kembali ke halaman pendaftaran event.
  ///
  /// Riwayat navigasi dibersihkan (`pushNamedAndRemoveUntil`) agar peserta
  /// tidak dapat kembali ke halaman pembayaran atau halaman tiket.
  void _startAutoRedirect() {
    if (_eventId.isEmpty) return;
    final total = widget.redirectDelay.inSeconds;
    if (total <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goToEventPage());
      return;
    }
    _secondsLeft = total;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _secondsLeft -= 1);
      if (_secondsLeft <= 0) {
        timer.cancel();
        _goToEventPage();
      }
    });
  }

  void _goToEventPage() {
    if (!mounted || _eventId.isEmpty) return;
    _countdownTimer?.cancel();
    Navigator.of(context).pushNamedAndRemoveUntil(
      AppRoutes.publicEventPath(_eventId),
      (route) => false,
    );
  }

  String _formatCurrency(double amount) {
    final str = amount.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(?:\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $str';
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final status = payment?.status;
    final success = _success;
    final registrationOnly = payment == null;
    final effectiveOrderId = widget.orderId ?? payment?.orderId ?? '-';
    final isExpired = status == AppConstants.paymentStatusExpired;
    final isCancelled = status == AppConstants.paymentStatusCancelled;
    final canRetry = !success && !isExpired && !isCancelled;
    final statusLabel = switch (status) {
      AppConstants.paymentStatusPaid => 'Lunas (PAID)',
      AppConstants.paymentStatusPending => 'Menunggu pembayaran (PENDING)',
      AppConstants.paymentStatusExpired => 'Kedaluwarsa (EXPIRED)',
      AppConstants.paymentStatusCancelled => 'Dibatalkan (CANCELLED)',
      AppConstants.paymentStatusFailed => 'Gagal (FAILED)',
      _ => success ? 'Lunas (PAID)' : 'Gagal (FAILED)',
    };
    final title = success
        ? registrationOnly
              ? 'Pendaftaran Berhasil!'
              : 'Pembayaran Berhasil!'
        : isExpired
        ? 'Pembayaran Kedaluwarsa'
        : isCancelled
        ? 'Pembayaran Dibatalkan'
        : 'Pembayaran Gagal';
    final description = success
        ? 'E-ticket (PDF + QR Code) dikirim ke alamat email yang sudah Anda '
              'konfirmasi. Tiket tidak ditampilkan di halaman ini.'
        : isExpired
        ? 'Batas waktu pembayaran sudah lewat sehingga tiket tidak diterbitkan. '
              'Silakan buat pesanan baru dari halaman event.'
        : isCancelled
        ? 'Pesanan ini dibatalkan sehingga tiket tidak diterbitkan.'
        : 'Transaksi simulasi tidak berhasil diselesaikan. Anda dapat mencoba '
              'lagi selama pesanan belum kedaluwarsa.';
    // Status email hanya ditampilkan bila tiket sudah terbit, dan isinya
    // mengikuti keadaan sebenarnya (bukan asumsi "berhasil").
    final showEmailStatus = success && widget.emailDelivery.results.isNotEmpty;
    final emailDelivered = widget.emailDelivery.delivered;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Status Transaksi'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ResponsivePage(
          child: ListView(
            key: const Key('payment-status-content'),
            padding: ResponsiveLayout.pagePadding(context, bottom: 32),
            children: <Widget>[
              const SizedBox(height: 8),
              Center(
                child: CircleAvatar(
                  radius: 42,
                  backgroundColor: success
                      ? Colors.green.shade50
                      : Colors.red.shade50,
                  child: Icon(
                    success ? Icons.check_circle : Icons.cancel,
                    color: success ? Colors.green : Colors.red,
                    size: 54,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeSectionHeading,
                  fontWeight: FontWeight.w600,
                  color: success ? AppTheme.offBlack : Colors.red.shade800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeBody,
                  height: 1.45,
                  color: AppTheme.neutralStrong,
                ),
              ),
              if (showEmailStatus) ...<Widget>[
                const SizedBox(height: 16),
                _buildEmailStatus(emailDelivered),
              ],
              if (success && _eventId.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                _buildRedirectNotice(),
              ],
              const SizedBox(height: 22),
              _buildReceipt(
                orderId: effectiveOrderId,
                payment: payment,
                statusLabel: statusLabel,
                success: success,
              ),
              const SizedBox(height: 26),
              _buildActions(
                success: success,
                canRetry: canRetry,
                orderId: effectiveOrderId,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Kartu status pengiriman email e-ticket (nyata, bukan asumsi).
  Widget _buildEmailStatus(bool emailDelivered) => Container(
    key: const Key('payment-email-status'),
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: emailDelivered ? Colors.green.shade50 : Colors.orange.shade50,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: emailDelivered ? Colors.green.shade200 : Colors.orange.shade200,
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(
          emailDelivered ? Icons.mark_email_read : Icons.mail_outline,
          color: emailDelivered
              ? Colors.green.shade700
              : Colors.orange.shade800,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            widget.emailDelivery.message,
            style: TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              height: 1.4,
              color: emailDelivered
                  ? Colors.green.shade800
                  : Colors.orange.shade900,
            ),
          ),
        ),
      ],
    ),
  );

  /// Pemberitahuan pengalihan otomatis ke halaman pendaftaran event.
  Widget _buildRedirectNotice() => Container(
    key: const Key('payment-status-redirect'),
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppTheme.primaryColor.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.autorenew, size: 18, color: AppTheme.primaryColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _secondsLeft > 0
                ? 'Mengembalikan Anda ke halaman pendaftaran dalam '
                      '$_secondsLeft detik...'
                : 'Mengembalikan Anda ke halaman pendaftaran...',
            style: const TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildReceipt({
    required String orderId,
    required PaymentModel? payment,
    required String statusLabel,
    required bool success,
  }) {
    final rows = <Widget>[
      _buildRow('ID Pesanan', orderId),
      if (payment != null) ...<Widget>[
        const Divider(height: 18),
        _buildRow('Metode Pembayaran', payment.vaBank ?? 'Virtual Account'),
        if (payment.virtualAccountNumber != null) ...<Widget>[
          const Divider(height: 18),
          _buildRow('Nomor VA', payment.virtualAccountNumber!),
        ],
        const Divider(height: 18),
        _buildRow(
          'Total Dibayar',
          _formatCurrency(payment.amount),
          isBold: true,
        ),
      ],
      const Divider(height: 18),
      _buildRow(
        'Status',
        statusLabel,
        textColor: success ? Colors.green.shade700 : Colors.red,
        isBold: true,
      ),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.neutralSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.warmLightGray),
      ),
      child: Column(children: rows),
    );
  }

  Widget _buildActions({
    required bool success,
    required bool canRetry,
    required String orderId,
  }) {
    final buttons = <Widget>[];
    if (success) {
      // Halaman tiket sengaja tidak ditawarkan: e-ticket hanya lewat email.
      if (_eventId.isNotEmpty) {
        buttons.add(
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              key: const Key('payment-status-back-to-event'),
              onPressed: _goToEventPage,
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text(
                'Kembali ke Halaman Pendaftaran',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeButton,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        );
      } else {
        buttons.add(
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(
                  builder: (_) => const EventListScreen(),
                ),
                (route) => false,
              ),
              child: const Text('Selesai'),
            ),
          ),
        );
      }
    } else {
      if (canRetry) {
        buttons.add(
          SizedBox(
            height: 50,
            child: ElevatedButton(
              key: const Key('payment-status-retry-button'),
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        PaymentScreen(orderId: orderId, eventId: _eventId),
                  ),
                );
              },
              child: const Text('Coba Bayar Lagi'),
            ),
          ),
        );
      }
      buttons.add(
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute<void>(builder: (_) => const EventListScreen()),
              (route) => false,
            ),
            child: const Text('Kembali ke Beranda Event'),
          ),
        ),
      );
    }
    return ResponsiveActions(children: buttons);
  }

  Widget _buildRow(
    String label,
    String value, {
    bool isBold = false,
    Color? textColor,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Expanded(
        flex: 2,
        child: Text(
          label,
          style: TextStyle(
            color: AppTheme.slateGray,
            fontSize: AppTheme.fontSizeLabel,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        flex: 3,
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            fontSize: AppTheme.fontSizeBody,
            color: textColor ?? AppTheme.offBlack,
          ),
        ),
      ),
    ],
  );
}
