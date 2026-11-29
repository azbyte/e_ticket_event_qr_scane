/// Kontrak HTTP layanan peserta berhasil mendaftar.
///
/// Memastikan klien memanggil endpoint yang benar, meneruskan kata kunci
/// pencarian ke server (bukan menyaring di klien), membaca nama berkas dari
/// `Content-Disposition`, dan memetakan kegagalan otorisasi.
library;

import 'package:e_ticket_event_qr_scane/core/errors/app_exception.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_operations/event_registration_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

EventRegistrationService _service(
  MockClient client, {
  String? token = 'token-organizer',
}) =>
    EventRegistrationService(client: client, tokenProvider: () async => token);

void main() {
  test('memanggil endpoint registrations dengan pencarian & limit', () async {
    Uri? requested;
    final client = MockClient((request) async {
      requested = request.url;
      return http.Response(
        '{"success":true,"count":1,"returned":1,"is_free_event":false,'
        '"registrations":[{"registration_number":"ORD-1","name":"Budi",'
        '"email":"budi@example.com","phone":"0812","ticket_type":"VIP",'
        '"ticket_price":150000,"payment_status":"PAID",'
        '"registered_at":"2026-11-20T03:00:00.000Z",'
        '"paid_at":"2026-11-20T03:05:00.000Z"}]}',
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final page = await _service(client).list('evt-1', search: 'budi', limit: 3);

    expect(requested?.path, '/api/events/evt-1/registrations');
    expect(requested?.queryParameters['search'], 'budi');
    expect(requested?.queryParameters['limit'], '3');
    expect(page.totalCount, 1);
    expect(page.isFreeEvent, isFalse);
    expect(page.registrations.single.name, 'Budi');
    expect(page.registrations.single.ticketPrice, 150000);
    expect(page.registrations.single.isPaid, isTrue);
  });

  test('ekspor membaca nama berkas dan jumlah baris dari server', () async {
    Uri? requested;
    final client = MockClient((request) async {
      requested = request.url;
      return http.Response(
        '\uFEFFNo,Nama Peserta\n1,Budi',
        200,
        headers: {
          'content-type': 'text/csv; charset=utf-8',
          'content-disposition':
              'attachment; filename="data_peserta_konser.csv"; '
              "filename*=UTF-8''data_peserta_konser.csv",
          'x-registration-count': '12',
        },
      );
    });

    final csv = await _service(client).exportCsv('evt-1');

    expect(requested?.path, '/api/events/evt-1/registrations/export');
    expect(csv.fileName, 'data_peserta_konser.csv');
    expect(csv.rowCount, 12);
    expect(csv.content.startsWith('\uFEFF'), isTrue);
  });

  test(
    'kegagalan otorisasi menjadi AuthException dengan pesan server',
    () async {
      final client = MockClient(
        (_) async => http.Response(
          '{"success":false,"message":"Anda tidak memiliki akses ke data peserta event ini."}',
          403,
          headers: {'content-type': 'application/json'},
        ),
      );

      await expectLater(
        _service(client).list('evt-1'),
        throwsA(
          isA<AuthException>()
              .having((error) => error.statusCode, 'statusCode', 403)
              .having(
                (error) => error.message,
                'message',
                contains('tidak memiliki akses'),
              ),
        ),
      );
    },
  );

  test('token sesi dikirim pada header Authorization', () async {
    String? authorization;
    final client = MockClient((request) async {
      authorization = request.headers['Authorization'];
      return http.Response('{"count":0,"registrations":[]}', 200);
    });

    await _service(client).list('evt-1');
    expect(authorization, 'Bearer token-organizer');
  });
}
