/// Halaman konfirmasi data peserta sebelum pesanan dibuat (PRD §7).
///
/// Alur: formulir → **konfirmasi nama & email** → pesanan/pembayaran. Halaman
/// ini memastikan peserta melihat kembali nama dan alamat email yang akan
/// dipakai mengirim e-ticket, karena tiket tidak lagi ditampilkan di aplikasi
/// setelah pembayaran berhasil. Bila data salah, peserta kembali ke formulir
/// (state isian tetap utuh) tanpa ada pesanan yang dibuat.
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as core;
import '../../../core/widgets/responsive_layout.dart';
import '../../../models/event/event_model.dart';
import '../../../models/event/ticket_type_model.dart';
import '../../../providers/order_provider.dart';
import '../../organizer/events/widgets/organizer_summary_widgets.dart';
import '../../payments/screens/payment_screen.dart';
import '../../payments/screens/payment_status_screen.dart';

/// Data formulir yang sudah tervalidasi dan menunggu konfirmasi peserta.
class PublicRegistrationDraft {
  const PublicRegistrationDraft({
    required this.event,
    required this.ticketType,
    required this.name,
    required this.email,
    this.phone = '',
    this.customFields = const <String, dynamic>{},
    required this.idempotencyKey,
  });

  final EventModel event;
  final TicketTypeModel ticketType;
  final String name;
  final String email;
  final String phone;

  /// Isian tambahan dari formulir dinamis event (tanpa name/email/phone).
  final Map<String, dynamic> customFields;

  /// Kunci idempotensi pesanan; berubah bila data yang dikirim berubah.
  final String idempotencyKey;

  /// Tanda tangan isian untuk mendeteksi perubahan data antar percobaan.
  String get signature => <String>[
    event.id,
    ticketType.id,
    name,
    email,
    phone,
    for (final entry in customFields.entries) '${entry.key}=${entry.value}',
  ].join('|');
}

class PublicRegistrationConfirmScreen extends StatefulWidget {
  const PublicRegistrationConfirmScreen({
    super.key,
    required this.draft,
    this.orderProvider,
  });

  final PublicRegistrationDraft draft;

  /// Dapat diganti pada test; default memakai provider aplikasi.
  final OrderProvider? orderProvider;

  @override
  State<PublicRegistrationConfirmScreen> createState() =>
      _PublicRegistrationConfirmScreenState();
}

class _PublicRegistrationConfirmScreenState
    extends State<PublicRegistrationConfirmScreen> {
  late final OrderProvider _orderProvider =
      widget.orderProvider ?? OrderProvider.instance;

  bool _isSubmitting = false;
  String? _error;

  String _priceLabel(double value) =>
      value <= 0 ? 'Gratis' : OrganizerFormatters.rupiah(value);

  Future<void> _continue() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final draft = widget.draft;
    final order = await _orderProvider.createOrder(
      eventId: draft.event.id,
      selectedTicketQuantities: <String, int>{draft.ticketType.id: 1},
      attendees: <Map<String, dynamic>>[
        <String, dynamic>{
          'ticket_type_id': draft.ticketType.id,
          'name': draft.name,
          'email': draft.email,
          if (draft.phone.isNotEmpty) 'phone': draft.phone,
          if (draft.customFields.isNotEmpty)
            'custom_fields': draft.customFields,
        },
      ],
      idempotencyKey: draft.idempotencyKey,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (order == null) {
      setState(() {
        _error =
            _orderProvider.error ?? 'Gagal membuat pesanan. Silakan coba lagi.';
      });
      return;
    }

    // Order gratis sudah PAID dan tiketnya terbit langsung (PRD §8). Kedua jalur
    // berakhir pada pemberitahuan hasil yang mengarahkan peserta kembali ke
    // halaman pendaftaran; halaman tiket tidak ditampilkan lagi.
    if (order.isPaid || order.grandTotal <= 0) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PaymentStatusScreen(
            orderId: order.id,
            eventId: draft.event.id,
            isSuccess: true,
            emailDelivery: _orderProvider.emailDelivery,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            PaymentScreen(orderId: order.id, eventId: draft.event.id),
      ),
    );
  }

  void _editData() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final keyboard = ResponsiveLayout.keyboardInset(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Konfirmasi Data')),
      body: SafeArea(
        child: ResponsivePage(
          child: ListView(
            key: const Key('public-confirm-content'),
            padding: ResponsiveLayout.pagePadding(
              context,
              bottom: 32 + keyboard,
            ),
            children: <Widget>[
              _buildIntro(),
              const SizedBox(height: 16),
              _buildAttendeeCard(draft),
              const SizedBox(height: 14),
              _buildOrderCard(draft),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 14),
                _buildError(_error!),
              ],
              const SizedBox(height: 24),
              ResponsiveActions(
                children: <Widget>[
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      key: const Key('public-confirm-continue'),
                      onPressed: _isSubmitting ? null : _continue,
                      icon: _isSubmitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline, size: 20),
                      label: Text(
                        _isSubmitting
                            ? 'Memproses...'
                            : draft.ticketType.price <= 0
                            ? 'Ya, Daftarkan Sekarang'
                            : 'Ya, Lanjut ke Pembayaran',
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeButton,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const Key('public-confirm-edit'),
                      onPressed: _isSubmitting ? null : _editData,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Kembali & Perbaiki Data'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIntro() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      CircleAvatar(
        radius: 20,
        backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
        child: const Icon(
          Icons.fact_check_outlined,
          color: AppTheme.primaryColor,
          size: 22,
        ),
      ),
      const SizedBox(width: 12),
      const Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Apakah nama dan email ini sudah benar?',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCardHeading,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'E-ticket hanya dikirim ke alamat email di bawah ini. Periksa '
              'kembali sebelum melanjutkan.',
              style: TextStyle(fontSize: AppTheme.fontSizeLabel, height: 1.45),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildAttendeeCard(PublicRegistrationDraft draft) {
    final extras = <Widget>[
      if (draft.phone.isNotEmpty) _reviewRow('Nomor telepon', draft.phone),
      for (final entry in draft.customFields.entries)
        _reviewRow(_humanizeKey(entry.key), entry.value.toString()),
    ];
    return Container(
      key: const Key('public-confirm-attendee'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Data peserta',
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.slateGray,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            draft.name,
            key: const Key('public-confirm-name'),
            style: const TextStyle(
              fontSize: AppTheme.fontSizeCardHeading,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(
                Icons.alternate_email,
                size: 18,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  draft.email,
                  key: const Key('public-confirm-email'),
                  style: const TextStyle(
                    fontSize: AppTheme.fontSizeBodyLarge,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          if (extras.isNotEmpty) ...<Widget>[
            const Divider(height: 22),
            ...extras,
          ],
        ],
      ),
    );
  }

  Widget _buildOrderCard(PublicRegistrationDraft draft) {
    final event = draft.event;
    final ticketPrice = draft.ticketType.price;
    final serviceFee = AppConstants.serviceFeeForSubtotal(ticketPrice);
    final grandTotal = AppConstants.grandTotalForSubtotal(ticketPrice);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            event.title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: AppTheme.fontSizeBodyLarge,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            core.DateUtils.formatDateTime(event.startDateTime),
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: Colors.grey.shade700,
            ),
          ),
          Text(
            event.location ?? event.onlineUrl ?? 'Online',
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: Colors.grey.shade700,
            ),
          ),
          const Divider(height: 22),
          _reviewRow(
            'Kategori tiket',
            draft.ticketType.name,
            trailing: Text(
              _priceLabel(ticketPrice),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  ticketPrice > 0 ? 'Biaya admin (10%)' : 'Biaya admin',
                  style: const TextStyle(
                    fontSize: AppTheme.fontSizeLabel,
                    color: AppTheme.slateGray,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                serviceFee > 0
                    ? OrganizerFormatters.rupiah(serviceFee)
                    : 'Gratis',
                key: const Key('public-confirm-service-fee'),
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeLabel,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Total pembayaran',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeBody,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _priceLabel(grandTotal),
                key: const Key('public-confirm-grand-total'),
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeBodyLarge,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildError(String message) => Container(
    key: const Key('public-confirm-error'),
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppTheme.softRedBg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppTheme.errorColor.withValues(alpha: 0.4)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Icon(Icons.error_outline, size: 18, color: AppTheme.errorColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              color: AppTheme.errorColor,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _reviewRow(String label, String value, {Widget? trailing}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final labelText = Text(
            label,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              color: AppTheme.slateGray,
            ),
          );
          final valueText = Text(
            value,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              fontWeight: FontWeight.w600,
            ),
          );
          // Layar sempit: label di atas nilai agar tidak ada teks yang
          // terpotong atau saling menekan.
          if (constraints.maxWidth < 300) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(child: labelText),
                      ?trailing,
                    ],
                  ),
                  const SizedBox(height: 2),
                  valueText,
                ],
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(width: 124, child: labelText),
                const SizedBox(width: 8),
                Expanded(child: valueText),
                if (trailing != null) ...<Widget>[
                  const SizedBox(width: 8),
                  trailing,
                ],
              ],
            ),
          );
        },
      );

  /// Ubah kunci field (`emergency_contact`) menjadi label yang terbaca.
  static String _humanizeKey(String key) {
    final words = key
        .replaceAll(RegExp('[_-]+'), ' ')
        .trim()
        .split(' ')
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return key;
    return words
        .map((word) => word[0].toUpperCase() + word.substring(1).toLowerCase())
        .join(' ');
  }
}
