import 'package:e_ticket_event_qr_scane/core/network/api_client.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_subscription_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingApiClient implements ApiClient {
  final List<({String method, String path, dynamic body, Map<String, dynamic>? query})>
  calls =
      <({String method, String path, dynamic body, Map<String, dynamic>? query})>[];

  Map<String, dynamic> nextResponse = <String, dynamic>{'success': true};

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    calls.add((method: 'GET', path: path, body: null, query: query));
    return nextResponse;
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    calls.add((method: 'POST', path: path, body: body, query: query));
    return nextResponse;
  }

  @override
  Future<Map<String, dynamic>> put(String path, {dynamic body}) async {
    calls.add((method: 'PUT', path: path, body: body, query: null));
    return nextResponse;
  }

  @override
  Future<Map<String, dynamic>> delete(String path) async {
    calls.add((method: 'DELETE', path: path, body: null, query: null));
    return nextResponse;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'mode API AdminSubscriptionService memanggil endpoint status dan extend serta memetakan starts_at/ends_at',
    () async {
      final api = _RecordingApiClient();
      final service = AdminSubscriptionService.forTesting(apiClient: api);

      api.nextResponse = <String, dynamic>{
        'success': true,
        'subscriptions': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'sub-1',
            'organizer_id': 'org-1',
            'organizer_name': 'EO Nusantara',
            'organizer_email': 'eo@example.com',
            'plan_id': 'pkg-pro',
            'plan_name': 'Professional',
            'status': 'active',
            'starts_at': '2026-11-01T00:00:00.000Z',
            'ends_at': '2027-01-15T00:00:00.000Z',
            'auto_renew': false,
            'last_payment_amount': '299000.00',
            'last_payment_date': '2026-11-01T00:05:00.000Z',
            'change_history': <Map<String, dynamic>>[
              <String, dynamic>{
                'from_plan': 'Starter (Gratis)',
                'to_plan': 'Professional',
                'changed_at': '2026-11-01T00:00:00.000Z',
                'reason': 'Upgrade mandiri oleh organizer',
              },
            ],
            'payment_history': <Map<String, dynamic>>[
              <String, dynamic>{
                'invoice_number': 'INV-SUB-001',
                'amount': '299000.00',
                'payment_method': 'Virtual Account (Simulasi)',
                'status': 'PAID',
                'paid_at': '2026-11-01T00:05:00.000Z',
              },
            ],
          },
        ],
      };

      final items = await service.getSubscriptions(
        statusFilter: 'ACTIVE',
        planFilter: 'pkg-pro',
        searchQuery: 'Nusantara',
      );
      expect(items, hasLength(1));
      expect(items.single.status, 'ACTIVE');
      expect(items.single.startDate.year, 2026);
      expect(items.single.startDate.month, 11);
      expect(items.single.endDate.year, 2027);
      expect(items.single.endDate.month, 1);
      expect(items.single.endDate.day, 15);
      expect(items.single.lastPaymentAmount, 299000);
      expect(items.single.lastPaymentDate.year, 2026);
      expect(items.single.lastPaymentDate.month, 11);
      expect(items.single.lastPaymentDate.day, 1);
      expect(items.single.changeHistory, hasLength(1));
      expect(items.single.changeHistory.single.fromPlan, 'Starter (Gratis)');
      expect(items.single.changeHistory.single.toPlan, 'Professional');
      expect(items.single.paymentHistory, hasLength(1));
      expect(items.single.paymentHistory.single.invoiceNumber, 'INV-SUB-001');
      expect(items.single.paymentHistory.single.amount, 299000);
      expect(items.single.paymentHistory.single.status, 'PAID');
      expect(api.calls.last.method, 'GET');
      expect(api.calls.last.path, '/admin/subscriptions');
      expect(api.calls.last.query, <String, dynamic>{
        'plan_id': 'pkg-pro',
        'status': 'ACTIVE',
        'search': 'Nusantara',
      });

      api.nextResponse = <String, dynamic>{'success': true};
      final suspended = await service.suspendSubscription(
        'sub-1',
        reason: 'Verifikasi tagihan',
        actorId: 'adm-1',
        actorName: 'Admin',
      );
      expect(suspended, isTrue);
      expect(api.calls.last.method, 'PUT');
      expect(api.calls.last.path, '/admin/subscriptions/sub-1/status');
      expect(api.calls.last.body, <String, dynamic>{
        'status': 'SUSPENDED',
        'reason': 'Verifikasi tagihan',
      });

      final activated = await service.activateSubscription(
        'sub-1',
        actorId: 'adm-1',
        actorName: 'Admin',
      );
      expect(activated, isTrue);
      expect(api.calls.last.method, 'PUT');
      expect(api.calls.last.path, '/admin/subscriptions/sub-1/status');
      expect(api.calls.last.body, <String, dynamic>{
        'status': 'ACTIVE',
        'reason': 'Diaktifkan kembali oleh admin',
      });

      final extended = await service.extendSubscription(
        'sub-1',
        14,
        reason: 'Kompensasi maintenance',
        actorId: 'adm-1',
        actorName: 'Admin',
      );
      expect(extended, isTrue);
      expect(api.calls.last.method, 'POST');
      expect(api.calls.last.path, '/admin/subscriptions/sub-1/extend');
      expect(api.calls.last.body, <String, dynamic>{
        'days': 14,
        'reason': 'Kompensasi maintenance',
      });
    },
  );

  test(
    'mode demo AdminSubscriptionService mencatat riwayat perubahan saat suspend, activate, dan extend',
    () async {
      final service = AdminSubscriptionService.instance;
      final before = await service.getSubscriptions();
      expect(before, isNotEmpty);

      final suspended = await service.suspendSubscription(
        'sub-003',
        reason: 'Audit pelanggaran demo',
        actorId: 'adm-demo',
        actorName: 'Admin Demo',
      );
      expect(suspended, isTrue);
      final afterSuspend = (await service.getSubscriptions()).firstWhere(
        (s) => s.id == 'sub-003',
      );
      expect(afterSuspend.status, 'SUSPENDED');
      expect(afterSuspend.autoRenew, isFalse);
      expect(afterSuspend.changeHistory, isNotEmpty);
      expect(
        afterSuspend.changeHistory.first.reason,
        contains('Ditangguhkan oleh admin: Audit pelanggaran demo'),
      );

      final activated = await service.activateSubscription(
        'sub-003',
        actorId: 'adm-demo',
        actorName: 'Admin Demo',
      );
      expect(activated, isTrue);
      final afterActivate = (await service.getSubscriptions()).firstWhere(
        (s) => s.id == 'sub-003',
      );
      expect(afterActivate.status, 'ACTIVE');
      expect(
        afterActivate.changeHistory.first.reason,
        contains('Diaktifkan kembali oleh admin'),
      );

      final extended = await service.extendSubscription(
        'sub-005',
        10,
        reason: 'Kompensasi gangguan demo',
        actorId: 'adm-demo',
        actorName: 'Admin Demo',
      );
      expect(extended, isTrue);
      final afterExtend = (await service.getSubscriptions()).firstWhere(
        (s) => s.id == 'sub-005',
      );
      expect(afterExtend.status, 'ACTIVE');
      expect(afterExtend.endDate.isAfter(DateTime.now()), isTrue);
      expect(
        afterExtend.changeHistory.first.reason,
        contains('Perpanjang masa aktif 10 hari: Kompensasi gangguan demo'),
      );
    },
  );
}
