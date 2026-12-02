import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/core/utils/qr_image_exporter.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/events/screens/organizer_event_detail_screen.dart';
import 'package:e_ticket_event_qr_scane/models/event/event_model.dart';
import 'package:e_ticket_event_qr_scane/models/event/ticket_type_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_contract.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'user-organizer-1',
    'name': 'Rina',
    'email': 'rina@example.com',
    'username': 'rina',
    'role': 'organizer',
  };

  @override
  Future<void> logout() async {}
}

class _FakeRepository implements OrganizerEventRepository {
  _FakeRepository({required this.event});

  final EventModel event;

  @override
  Future<EventModel> getEvent({
    required String ownerId,
    required String eventId,
  }) async => event;

  @override
  Future<List<TicketTypeModel>> listTicketTypes({
    required String ownerId,
    required String eventId,
  }) async => const <TicketTypeModel>[];

  @override
  Future<OrganizerEventSummary> eventSummary({
    required String ownerId,
    required String eventId,
  }) async => const OrganizerEventSummary(
    eventId: 'evt-qr-1',
    status: OrganizerEventStatus.published,
  );

  @override
  Future<List<OrganizerEventSalesPoint>> salesPoints({
    required String ownerId,
    required String eventId,
  }) async => const <OrganizerEventSalesPoint>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

EventModel _event({required String status}) => EventModel(
  id: 'evt-qr-1',
  organizerId: 'user-organizer-1',
  title: 'Konser Musik Nusantara 2026',
  category: 'Musik',
  startDateTime: DateTime(2026, 12, 10, 19),
  endDateTime: DateTime(2026, 12, 10, 22),
  eventType: OrganizerEventFormat.offline,
  location: 'Jakarta',
  status: status,
  publicUrl: status == OrganizerEventStatus.published
      ? 'https://example.test/e/evt-qr-1'
      : null,
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _scrollToQrCard(WidgetTester tester) async {
  final target = find.byKey(const Key('event-public-qr-download'));
  for (var i = 0; i < 6 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -350));
    await _settle(tester);
  }
  await tester.ensureVisible(target);
  await _settle(tester);
}

void main() {
  group('Download QR Pendaftaran Peserta', () {
    test('QrImageExporter menghasilkan PNG valid dan nama berkas aman', () async {
      expect(
        QrImageExporter.buildFileName('Konser Musik Nusantara 2026!'),
        'qr-pendaftaran-konser-musik-nusantara-2026.png',
      );
      final bytes = await QrImageExporter.renderPngBytes(
        'https://example.test/e/evt-qr-1',
        size: 160,
        quietZone: 12,
      );
      expect(bytes.length, greaterThan(100));
      // PNG signature header: 89 50 4E 47
      expect(bytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
    });

    testWidgets(
      'tombol Download QR berikon unduh menggantikan Pratinjau dan QR dapat diketuk untuk unduh',
      (tester) async {
        tester.view.physicalSize = const Size(480, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final downloads = <({String data, String fileName})>[];

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: OrganizerEventDetailScreen(
                eventId: 'evt-qr-1',
                ownerId: 'user-organizer-1',
                repository: _FakeRepository(
                  event: _event(status: OrganizerEventStatus.published),
                ),
                qrDownloader: ({required data, required fileName}) async {
                  downloads.add((data: data, fileName: fileName));
                  return '/tmp/$fileName';
                },
              ),
            ),
          ),
        );
        await _settle(tester);
        await _scrollToQrCard(tester);

        expect(find.text('Download QR'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('event-public-qr-download')),
            matching: find.byIcon(Icons.download_outlined),
          ),
          findsOneWidget,
        );
        expect(find.text('Pratinjau'), findsNothing);

        // Tap tombol Download QR
        await tester.tap(find.byKey(const Key('event-public-qr-download')));
        await _settle(tester);

        expect(downloads.length, 1);
        expect(downloads.first.data, contains('/e/evt-qr-1'));
        expect(
          downloads.first.fileName,
          'qr-pendaftaran-konser-musik-nusantara-2026.png',
        );
        expect(
          find.textContaining('QR pendaftaran diunduh'),
          findsOneWidget,
        );

        // Tap gambar QR langsung juga mengunduh
        await tester.ensureVisible(
          find.byKey(const Key('registration-qr-download-tap')),
        );
        await _settle(tester);
        await tester.tap(find.byKey(const Key('registration-qr-download-tap')));
        await _settle(tester);
        expect(downloads.length, 2);
      },
    );

    testWidgets('tombol Download QR nonaktif saat event masih draft', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(480, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: OrganizerEventDetailScreen(
              eventId: 'evt-qr-1',
              ownerId: 'user-organizer-1',
              repository: _FakeRepository(
                event: _event(status: OrganizerEventStatus.draft),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      await _scrollToQrCard(tester);

      final button = tester.widget<ButtonStyleButton>(
        find.byKey(const Key('event-public-qr-download')),
      );
      expect(button.onPressed, isNull);
      expect(find.byKey(const Key('registration-qr-download-tap')), findsNothing);
    });
  });
}
