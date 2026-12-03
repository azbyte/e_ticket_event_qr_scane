import 'package:e_ticket_event_qr_scane/core/constants/app_constants.dart';
import 'package:e_ticket_event_qr_scane/models/order/order_model.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_settings_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'parsePlatformSettings membaca pengaturan aktif dan mengabaikan key tarif lama',
    () {
      final parsed = parsePlatformSettings(<String, dynamic>{
        'platform_name': <String, dynamic>{'value': 'Tiketku'},
        'support_email': 'cs@tiketku.id',
        'contact_phone': '+62 811-0000-1111',
        'order_payment_timeout_minutes': <String, dynamic>{'value': 90},
        'refund_policy_summary': 'Refund H-2 sebelum acara.',
        'ticket_commission_rate': 5,
        'fixed_service_fee': 5000,
      });

      expect(parsed.platformName, 'Tiketku');
      expect(parsed.contactEmail, 'cs@tiketku.id');
      expect(parsed.contactPhone, '+62 811-0000-1111');
      expect(parsed.orderPaymentTimeoutMinutes, 90);
      expect(parsed.refundPolicySummary, 'Refund H-2 sebelum acara.');
    },
  );

  test(
    'biaya admin 10% pada klien konsisten dengan payload order backend untuk order berbayar dan gratis',
    () {
      for (final subtotal in <double>[0, 10000, 50000, 75000, 333]) {
        final expectedFee = AppConstants.serviceFeeForSubtotal(subtotal);
        final expectedTotal = AppConstants.grandTotalForSubtotal(subtotal);

        final order = OrderModel.fromJson(<String, dynamic>{
          'id': 'ord-$subtotal',
          'order_number': 'ORD-100',
          'user_id': 'usr-1',
          'event_id': 'evt-1',
          'status': subtotal == 0 ? 'paid' : 'pending_payment',
          'total_amount': subtotal,
          'service_fee': expectedFee,
          'grand_total': expectedTotal,
          'items': const <Map<String, dynamic>>[],
        });

        expect(order.serviceFee, expectedFee);
        expect(order.grandTotal, expectedTotal);
      }

      expect(AppConstants.serviceFeeForSubtotal(0), 0);
      expect(AppConstants.grandTotalForSubtotal(0), 0);
      expect(AppConstants.serviceFeeForSubtotal(75000), 7500);
      expect(AppConstants.grandTotalForSubtotal(75000), 82500);
      expect(AppConstants.serviceFeeForSubtotal(333), 33.3);
      expect(AppConstants.grandTotalForSubtotal(333), 366.3);
    },
  );
}
