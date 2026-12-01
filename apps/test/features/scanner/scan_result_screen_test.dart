import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:e_ticket_event_qr_scane/features/scanner/screens/scan_result_screen.dart';
import 'package:e_ticket_event_qr_scane/providers/check_in_provider.dart';
import 'package:e_ticket_event_qr_scane/services/check_in/check_in_service.dart';
import 'package:e_ticket_event_qr_scane/services/scanner/scanner_service.dart';

class _StubScannerService extends ScannerService {
  _StubScannerService({required this.validationResponse, required this.checkInResponse});

  final Map<String, dynamic> validationResponse;
  final Map<String, dynamic> checkInResponse;

  @override
  Future<Map<String, dynamic>> validateTicket(String token, {String? eventId}) async =>
      validationResponse;

  @override
  Future<Map<String, dynamic>> recordCheckIn({
    required String ticketId,
    required String eventId,
    required String staffId,
    String staffName = 'Staf Event',
    bool isOffline = false,
    String? token,
  }) async =>
      checkInResponse;
}

class _StubCheckInService extends CheckInService {
  @override
  Future<List<Map<String, dynamic>>> listCheckIns({
    required String eventId,
    Map<String, dynamic>? query,
  }) async =>
      const [];

  @override
  Future<List<Map<String, dynamic>>> listAttendees({required String eventId}) async =>
      const [];
}

void main() {
  group('ScanResultScreen Nama Event', () {
    testWidgets('menampilkan event_title sesuai tiket yang dibeli', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ScanResultScreen(
            result: {
              'status': 'valid',
              'valid': true,
              'ticket': {
                'ticket_code': 'ETK-100200',
                'attendee_name': 'Sari Wulandari',
                'attendee_email': 'sari@example.com',
                'ticket_type_name': 'VIP Pass',
                'event_title': 'Konser Musik Nusantara 2026',
              },
            },
          ),
        ),
      );

      expect(find.text('Konser Musik Nusantara 2026'), findsOneWidget);
      expect(find.text('Tech Innovation Summit 2026'), findsNothing);
    });

    testWidgets('mendukung nested events.title dan tidak jatuh ke event demo', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ScanResultScreen(
            result: {
              'status': 'wrong_event',
              'valid': false,
              'message': 'Tiket tidak berlaku untuk event ini.',
              'ticket': {
                'ticket_code': 'ETK-300400',
                'attendee_name': 'Budi Santoso',
                'attendee_email': 'budi@example.com',
                'ticket_type_name': 'Regular',
                'events': {'title': 'Workshop Flutter Surabaya'},
              },
            },
          ),
        ),
      );

      expect(find.text('Workshop Flutter Surabaya'), findsOneWidget);
      expect(find.text('Tech Innovation Summit 2026'), findsNothing);
    });

    testWidgets('menampilkan Tidak diketahui saat tiket invalid dan tidak ditemukan', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ScanResultScreen(
            result: {
              'status': 'invalid',
              'valid': false,
              'ticket': null,
            },
          ),
        ),
      );

      expect(find.text('Tidak diketahui'), findsNWidgets(2));
      expect(find.text('Tech Innovation Summit 2026'), findsNothing);
    });

    test('CheckInProvider mempertahankan event_title dari hasil validasi/check-in', () async {
      final provider = CheckInProvider(
        _StubCheckInService(),
        scannerService: _StubScannerService(
          validationResponse: {
            'valid': true,
            'status': 'VALID',
            'ticket': {
              'id': 'tkt-99',
              'ticket_code': 'ETK-990011',
              'attendee_name': 'Andi',
              'ticket_type_name': 'Early Bird',
              'event_title': 'Festival Kuliner Bandung',
            },
          },
          checkInResponse: {
            'success': true,
            'check_in': {'id': 'chk-99'},
            'ticket': {
              'id': 'tkt-99',
              'status': 'checked_in',
              'checked_in_at': '2026-12-01T12:00:00Z',
            },
          },
        ),
      );

      final result = await provider.processTicketScan(
        'ETK-990011',
        staffId: 'stf-1',
        eventId: 'evt-99',
      );

      final ticket = result['ticket'] as Map<String, dynamic>;
      expect(ticket['event_title'], equals('Festival Kuliner Bandung'));
      expect(ticket['status'], equals('checked_in'));
    });
  });
}
