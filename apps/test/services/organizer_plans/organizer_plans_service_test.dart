import 'package:e_ticket_event_qr_scane/core/network/api_client.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_plans/organizer_plans_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingApiClient implements ApiClient {
  final List<({String method, String path, dynamic body})> calls =
      <({String method, String path, dynamic body})>[];
  Map<String, dynamic> nextResponse = <String, dynamic>{'success': true};

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    calls.add((method: 'GET', path: path, body: null));
    return nextResponse;
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    calls.add((method: 'POST', path: path, body: body));
    return nextResponse;
  }

  @override
  Future<Map<String, dynamic>> put(String path, {dynamic body}) async {
    calls.add((method: 'PUT', path: path, body: body));
    return nextResponse;
  }

  @override
  Future<Map<String, dynamic>> delete(String path) async {
    calls.add((method: 'DELETE', path: path, body: null));
    return nextResponse;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('plan DB menampilkan harga, durasi, batas, dan benefit yang terbaca', () {
    final plan = OrganizerPlanModel.fromJson(<String, dynamic>{
      'id': 'plan-custom',
      'name': 'Professional',
      'description': 'Paket untuk event profesional',
      'is_free': false,
      'price': 125000,
      'duration_value': 3,
      'duration_unit': 'MONTH',
      'max_active_events': 4,
      'max_tickets_per_event': 500,
      'max_staff_per_event': 6,
      'features': <String, dynamic>{
        'has_advanced_reports': true,
        'has_export_attendees': false,
      },
    });

    expect(plan.priceDescription, 'Rp 125.000 / 3 bulan');
    expect(plan.description, 'Paket untuk event profesional');
    expect(plan.maxTicketsPerEvent, 500);
    expect(plan.features, contains('Maksimal 500 tiket/event'));
    expect(plan.features, contains('Laporan lanjutan'));
    expect(plan.features, isNot(contains('has_advanced_reports: true')));
    expect(plan.features, isNot(contains('has_export_attendees: false')));
  });

  test(
    'getCurrentSubscription memetakan plan.name, ends_at, organizer_id, dan mengembalikan null saat subscription null',
    () async {
      final api = _RecordingApiClient();
      final service = OrganizerPlansService.forTesting(apiClient: api);

      api.nextResponse = <String, dynamic>{
        'success': true,
        'subscription': <String, dynamic>{
          'id': 'sub-10',
          'organizer_id': 'org-99',
          'plan_id': 'plan-pro',
          'status': 'active',
          'starts_at': '2026-11-15T00:00:00.000Z',
          'ends_at': '2027-02-20T00:00:00.000Z',
          'auto_renew': false,
          'plan': <String, dynamic>{'id': 'plan-pro', 'name': 'Professional'},
          'pending_payment': <String, dynamic>{
            'id': 'pay-pend-1',
            'subscription_id': 'sub-pending-2',
            'invoice_number': 'INV-SUB-900',
            'plan_name': 'Enterprise Event',
            'amount': 999000,
            'status': 'pending',
            'virtual_account_number': '8800112233445566',
          },
        },
      };

      final sub = await service.getCurrentSubscription();
      expect(sub, isNotNull);
      expect(sub!.organizerId, 'org-99');
      expect(sub.planName, 'Professional');
      expect(sub.startDate.year, 2026);
      expect(sub.startDate.month, 11);
      expect(sub.endDate.year, 2027);
      expect(sub.endDate.month, 2);
      expect(sub.endDate.day, 20);
      expect(sub.pendingPayment?.id, 'pay-pend-1');
      expect(sub.pendingPayment?.virtualAccountNumber, '8800112233445566');

      api.nextResponse = <String, dynamic>{
        'success': true,
        'subscription': null,
      };
      final emptySub = await service.getCurrentSubscription();
      expect(emptySub, isNull);
    },
  );

  test(
    'subscribePlan dan simulateSubscriptionPayment memanggil endpoint checkout dan simulasi pembayaran langganan',
    () async {
      final api = _RecordingApiClient();
      final service = OrganizerPlansService.forTesting(apiClient: api);

      api.nextResponse = <String, dynamic>{
        'success': true,
        'payment_status': 'pending_payment',
        'payment': <String, dynamic>{
          'id': 'pay-sub-1',
          'subscription_id': 'sub-pro',
          'invoice_number': 'INV-SUB-1',
          'plan_name': 'Professional',
          'amount': 299000,
          'status': 'pending',
          'virtual_account_number': '8800123456789012',
          'va_bank': 'Simulasi Virtual Account',
        },
        'subscription': <String, dynamic>{
          'id': 'sub-pro',
          'organizer_id': 'org-1',
          'plan_id': 'plan-pro',
          'status': 'pending_payment',
          'starts_at': '2026-12-03T00:00:00.000Z',
          'ends_at': '2027-01-03T00:00:00.000Z',
          'plan': <String, dynamic>{'id': 'plan-pro', 'name': 'Professional'},
        },
      };

      final checkout = await service.subscribePlan('plan-pro');
      expect(checkout.requiresPayment, isTrue);
      expect(checkout.payment?.id, 'pay-sub-1');
      expect(checkout.payment?.virtualAccountNumber, '8800123456789012');
      expect(api.calls.last.path, '/subscriptions');
      expect(api.calls.last.body, <String, dynamic>{'planId': 'plan-pro'});

      api.nextResponse = <String, dynamic>{
        'success': true,
        'payment': <String, dynamic>{
          'id': 'pay-sub-1',
          'subscription_id': 'sub-pro',
          'invoice_number': 'INV-SUB-1',
          'plan_name': 'Professional',
          'amount': 299000,
          'status': 'paid',
          'virtual_account_number': '8800123456789012',
        },
        'subscription': <String, dynamic>{
          'id': 'sub-pro',
          'organizer_id': 'org-1',
          'plan_id': 'plan-pro',
          'status': 'active',
          'starts_at': '2026-12-03T00:00:00.000Z',
          'ends_at': '2027-01-03T00:00:00.000Z',
          'plan': <String, dynamic>{'id': 'plan-pro', 'name': 'Professional'},
        },
      };

      final sim = await service.simulateSubscriptionPayment(
        paymentId: 'pay-sub-1',
        simulateSuccess: true,
      );
      expect(sim.payment.status, 'paid');
      expect(sim.subscription?.status, 'active');
      expect(sim.subscription?.planName, 'Professional');
      expect(api.calls.last.method, 'POST');
      expect(api.calls.last.path, '/subscriptions/payments/simulate');
      expect(api.calls.last.body, <String, dynamic>{
        'payment_id': 'pay-sub-1',
        'simulate_success': true,
      });

      api.nextResponse = <String, dynamic>{
        'success': true,
        'payments': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'pay-sub-1',
            'subscription_id': 'sub-pro',
            'invoice_number': 'INV-SUB-1',
            'plan_name': 'Professional',
            'amount': '299000.00',
            'payment_method': 'Virtual Account (Simulasi)',
            'status': 'paid',
            'created_at': '2026-12-03T10:00:00.000Z',
          },
          <String, dynamic>{
            'id': 'pay-sub-free',
            'subscription_id': 'sub-free',
            'invoice_number': 'INV-SUB-FREE',
            'plan': <String, dynamic>{'name': 'Starter (Gratis)'},
            'amount': '0',
            'method': 'FREE',
            'status': 'paid',
            'created_at': '2026-12-01T10:00:00.000Z',
          },
        ],
      };

      final history = await service.getTransactionHistory();
      expect(history, hasLength(2));
      expect(history.first.planName, 'Professional');
      expect(history.first.paymentMethod, 'Virtual Account (Simulasi)');
      expect(history.first.amount, 299000);
      expect(history.first.status, 'paid');
      expect(history.last.planName, 'Starter (Gratis)');
      expect(history.last.paymentMethod, 'Gratis (Aktivasi Langsung)');
    },
  );

test('plan berbasis kuota menampilkan kuota event dan harga tanpa satuan waktu', () {
  final plan = OrganizerPlanModel.fromJson(<String, dynamic>{
    'id': 'plan-event-pro',
    'name': 'Event Pro',
    'description': 'Paket kuota event',
    'is_free': false,
    'price': 100000,
    'billing_mode': 'event_quota',
    'events_quota': 10,
    'max_active_events': 5,
    'max_tickets_per_event': 500,
    'max_staff_per_event': 6,
    'features': <String, dynamic>{'has_export_attendees': true},
  });

  expect(plan.isEventQuotaBased, isTrue);
  expect(plan.billingModeLabel, 'PAKET BERBASIS KUOTA EVENT');
  expect(plan.limitLabel, 'Kuota: 10 event');
  expect(plan.priceLabel, 'Rp 100.000');
  expect(plan.priceDescription, 'Rp 100.000');
  expect(plan.features, contains('Maksimal 500 tiket/event'));
  expect(plan.features, contains('Ekspor data peserta'));
  // Batas "event aktif" tidak ditampilkan ganda pada paket kuota.
  expect(plan.features, isNot(contains('Hingga 5 event aktif')));
});

test('plan berbasis durasi menampilkan masa aktif dan label paket berbasis waktu', () {
  final plan = OrganizerPlanModel.fromJson(<String, dynamic>{
    'id': 'plan-premium',
    'name': 'Premium',
    'is_free': false,
    'price': 150000,
    'billing_mode': 'duration',
    'duration_value': 3,
    'duration_unit': 'MONTH',
    'max_tickets_per_event': 500,
    'features': <String, dynamic>{},
  });

  expect(plan.isEventQuotaBased, isFalse);
  expect(plan.billingModeLabel, 'PAKET BERBASIS WAKTU');
  expect(plan.limitLabel, 'Masa aktif: 3 bulan');
  expect(plan.priceDescription, 'Rp 150.000 / 3 bulan');
});

test('langganan memetakan kuota event dan menghitung sisa kuota', () {
  final sub = OrganizerSubscriptionModel.fromJson(<String, dynamic>{
    'id': 'sub-quota-1',
    'organizer_id': 'org-7',
    'plan_id': 'plan-event-pro',
    'status': 'active',
    'billing_mode': 'event_quota',
    'starts_at': '2026-12-01T00:00:00.000Z',
    'ends_at': '2126-12-01T00:00:00.000Z',
    'events_quota': 10,
    'events_used': 3,
    'plan': <String, dynamic>{
      'id': 'plan-event-pro',
      'name': 'Event Pro',
      'billing_mode': 'event_quota',
      'events_quota': 10,
    },
  });

  expect(sub.isEventQuotaBased, isTrue);
  expect(sub.quota, 10);
  expect(sub.eventsUsed, 3);
  expect(sub.eventsRemaining, 7);
  expect(sub.planName, 'Event Pro');
  expect(sub.startDate.year, 2026);

  final exhausted = sub.copyWith(eventsUsed: 10);
  expect(exhausted.eventsRemaining, 0);

  final durationSub = OrganizerSubscriptionModel.fromJson(<String, dynamic>{
    'id': 'sub-pro',
    'organizer_id': 'org-7',
    'plan_id': 'plan-pro',
    'status': 'active',
    'starts_at': '2026-11-15T00:00:00.000Z',
    'ends_at': '2027-02-20T00:00:00.000Z',
    'plan': <String, dynamic>{'id': 'plan-pro', 'name': 'Professional'},
  });
  expect(durationSub.isEventQuotaBased, isFalse);
});

}
