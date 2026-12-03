/// Layar simulasi pembayaran Virtual Account untuk paket langganan Organizer.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as app_date;
import '../../../core/widgets/responsive_layout.dart';
import '../../../services/organizer_plans/organizer_plans_service.dart';

class SubscriptionPaymentScreen extends StatefulWidget {
  const SubscriptionPaymentScreen({
    super.key,
    required this.paymentId,
    this.initialPayment,
    this.service,
  });

  final String paymentId;
  final SubscriptionPaymentModel? initialPayment;
  final OrganizerPlansService? service;

  @override
  State<SubscriptionPaymentScreen> createState() =>
      _SubscriptionPaymentScreenState();
}

class _SubscriptionPaymentScreenState extends State<SubscriptionPaymentScreen> {
  late final OrganizerPlansService _service =
      widget.service ?? OrganizerPlansService.instance;

  SubscriptionPaymentModel? _payment;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _payment = widget.initialPayment;
    if (_payment != null) {
      _isLoading = false;
    } else {
      _loadPayment();
    }
  }

  String _errorMessage(Object error) {
    if (error is AppException) return error.message;
    if (error is FormatException) return error.message;
    return error.toString();
  }

  String _formatCurrency(double amount) {
    final str = amount.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    return 'Rp $str';
  }

  Future<void> _loadPayment() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final payment = await _service.getSubscriptionPayment(widget.paymentId);
      if (!mounted) return;
      setState(() {
        _payment = payment;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = _errorMessage(error);
        _isLoading = false;
      });
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('$label berhasil disalin ke clipboard!'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _handleSimulation({required bool success}) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await _service.simulateSubscriptionPayment(
        paymentId: widget.paymentId,
        simulateSuccess: success,
      );
      if (!mounted) return;
      setState(() {
        _payment = result.payment;
        _isSubmitting = false;
      });
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text(
              success
                  ? 'Pembayaran paket ${result.payment.planName} berhasil. Paket kini aktif.'
                  : 'Simulasi pembayaran gagal. Anda dapat mencoba ulang.',
            ),
            backgroundColor: success ? Colors.green.shade700 : Colors.red.shade700,
          ),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('Simulasi pembayaran gagal: ${_errorMessage(error)}')),
        );
    }
  }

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
      appBar: AppBar(title: const Text('Pembayaran Paket Langganan')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _payment == null
          ? Center(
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
                      _loadError ?? 'Data pembayaran langganan tidak ditemukan.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadPayment,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            )
          : _buildContent(_payment!),
    );
  }

  Widget _buildContent(SubscriptionPaymentModel payment) {
    final isPaid = payment.status == 'paid' || payment.status == 'success';
    final isPending = payment.status == 'pending';
    final isFailed = payment.status == 'failed';
    final isExpired = payment.status == 'expired';
    final isCancelled = payment.status == 'cancelled';

    final vaNumber = payment.virtualAccountNumber ?? '8800123456789000';
    final bankName = payment.vaBank ?? 'Simulasi Virtual Account';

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
        ? 'Paket ${payment.planName} Anda telah aktif.'
        : isPending
        ? 'Batas waktu: ${app_date.DateUtils.formatDateTime(payment.expiresAt ?? DateTime.now().add(const Duration(hours: 24)))}'
        : isExpired
        ? 'Batas waktu pembayaran sudah lewat. Silakan pilih paket kembali.'
        : isCancelled
        ? 'Invoice pembayaran paket ini telah dibatalkan.'
        : 'Simulasi pembayaran gagal. Anda dapat mencoba lagi selama invoice belum kedaluwarsa.';

    final statusColor = isPaid
        ? Colors.green
        : isPending
        ? Colors.amber.shade800
        : Colors.red.shade700;

    return ResponsivePage(
      child: SingleChildScrollView(
        padding: ResponsiveLayout.pagePadding(context, bottom: 88),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: statusColor.withValues(alpha: 0.3)),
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

            if (isPending || isFailed) ...[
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
                    const SizedBox(height: 12),
                    Text(
                      'Paket: ${payment.planName}',
                      style: TextStyle(
                        color: AppTheme.offBlack,
                        fontSize: AppTheme.fontSizeLabel,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Invoice: ${payment.invoiceNumber}',
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: AppTheme.fontSizeCaption,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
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
                      '5. Konfirmasi pembayaran untuk mengaktifkan paket ${payment.planName}.',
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
                      '4. Tagihan paket langganan akan otomatis lunas.',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeLabel,
                        height: 1.5,
                        color: AppTheme.neutralDeep,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.pureWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.subtleGray),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan Transaksi Paket',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTheme.fontSizeBodyLarge,
                      ),
                    ),
                    const Divider(height: 20),
                    Text('Paket: ${payment.planName}'),
                    const SizedBox(height: 4),
                    Text('Invoice: ${payment.invoiceNumber}'),
                    const SizedBox(height: 4),
                    Text('Total: ${_formatCurrency(payment.amount)}'),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            ResponsiveActions(
              children: <Widget>[
                if (isPending) ...[
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      key: const Key('subscription-payment-simulate-success'),
                      onPressed: _isSubmitting
                          ? null
                          : () => _handleSimulation(success: true),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline),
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
                      key: const Key('subscription-payment-simulate-fail'),
                      onPressed: _isSubmitting
                          ? null
                          : () => _handleSimulation(success: false),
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
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      key: const Key('subscription-payment-done'),
                      onPressed: () {
                        ScaffoldMessenger.of(context).clearSnackBars();
                        Navigator.of(context).pop(true);
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Kembali ke Paket & Langganan'),
                      style: ElevatedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  if (isFailed)
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        key: const Key('subscription-payment-retry'),
                        onPressed: _isSubmitting
                            ? null
                            : () => _handleSimulation(success: true),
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
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Kembali'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
