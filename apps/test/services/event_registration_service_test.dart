import 'package:e_ticket_event_qr_scane/services/organizer_operations/event_registration_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('parses current form definitions and stored custom answers', () async {
    final service = EventRegistrationService(
      client: MockClient(
        (_) async => http.Response('''
          {
            "attendee_fields": [
              {"key":"name","label":"Nama","type":"text","required":true},
              {"key":"email","label":"Email","type":"text","required":true},
              {"key":"nim","label":"NIM","type":"text","required":false}
            ],
            "registrations": [
              {
                "registration_sequence":4,
                "name":"Ayu",
                "email":"ayu@example.com",
                "custom_fields":{"nim":"12345"},
                "payment_started_at":"2026-11-20T03:00:00.000Z",
                "paid_at":"2026-11-20T03:30:00.000Z"
              }
            ],
            "count":1,
            "is_free_event":true
          }
          ''', 200),
      ),
      tokenProvider: () async => null,
    );

    final page = await service.list('event-1');

    expect(page.attendeeFields.map((field) => field.key), [
      'name',
      'email',
      'nim',
    ]);
    expect(page.registrations.single.registrationSequence, 4);
    expect(page.registrations.single.customFields['nim'], '12345');
    expect(
      page.registrations.single.paymentStartedAt,
      DateTime.parse('2026-11-20T03:00:00.000Z'),
    );
    expect(
      page.registrations.single.paidAt,
      DateTime.parse('2026-11-20T03:30:00.000Z'),
    );
  });
}
