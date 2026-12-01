/// Regresi halaman awal pendaftaran publik (`/e/{eventId}`).
///
/// Memastikan banner, informasi acara, kontak panitia, dan tombol `Daftar
/// Sekarang` bekerja tanpa mengubah tujuan navigasi ke formulir pendaftaran.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/public_event/screens/public_event_screen.dart';
import 'package:e_ticket_event_qr_scane/models/event/event_model.dart';
import 'package:e_ticket_event_qr_scane/models/event/ticket_type_model.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/public_event/public_event_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service event publik palsu (tanpa HTTP).
class _FakeService extends PublicEventService {
  _FakeService(this.data);

  final PublicEventData data;

  @override
  Future<PublicEventData> loadEvent(String eventId) async => data;
}

EventModel _event({
  String? contactInfo = 'panitia@example.com | 0812-3456-7890',
  String? description = 'Konser musik tahunan bersama musisi nasional.',
  String? posterUrl,
  String? location = 'Padang',
  String? onlineUrl,
  String eventType = 'offline',
  String? category = 'Musik',
  String? organizerName = 'Panitia Seni Nusantara',
  String? publicInfo,
}) => EventModel(
  id: 'evt-1',
  organizerId: 'org-1',
  title: 'Konser Musik Nusantara',
  description: description,
  posterUrl: posterUrl,
  category: category,
  startDateTime: DateTime(2026, 12, 5, 19),
  endDateTime: DateTime(2026, 12, 5, 22),
  eventType: eventType,
  location: location,
  onlineUrl: onlineUrl,
  contactInfo: contactInfo,
  organizerName: organizerName,
  publicInfo: publicInfo,
  status: 'published',
  isPublic: true,
);

TicketTypeModel _ticket({double price = 50000, int quota = 20}) =>
    TicketTypeModel(
      id: 'tt-1',
      eventId: 'evt-1',
      name: 'Reguler',
      price: price,
      quota: quota,
    );

PublicEventData _data({EventModel? event, List<TicketTypeModel>? tickets}) =>
    PublicEventData(
      event: event ?? _event(),
      ticketTypes: tickets ?? <TicketTypeModel>[_ticket()],
    );

/// Merekam nama route yang dibuka.
class _RouteLog extends NavigatorObserver {
  final List<String?> pushed = <String?>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route.settings.name);
    super.didPush(route, previousRoute);
  }
}

Future<_RouteLog> _pump(
  WidgetTester tester, {
  PublicEventData? data,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final log = _RouteLog();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      navigatorObservers: <NavigatorObserver>[log],
      home: PublicEventScreen(
        eventId: 'evt-1',
        service: _FakeService(data ?? _data()),
      ),
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const Scaffold(body: Text('Formulir Pendaftaran')),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return log;
}

/// Menggulir halaman sampai elemen yang diminta tampil.
///
/// `ListView` hanya membangun anak yang terlihat, sehingga bagian bawah halaman
/// (deskripsi, kategori tiket, kontak panitia) perlu digulir lebih dulu.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

void main() {
  group('Halaman awal pendaftaran', () {
    testWidgets('menampilkan informasi acara dan banner alternatif', (
      tester,
    ) async {
      await _pump(tester);

      expect(find.byKey(const Key('public-event-content')), findsOneWidget);
      expect(find.text('Konser Musik Nusantara'), findsOneWidget);
      expect(find.text('Musik'), findsOneWidget);
      expect(find.text('OFFLINE'), findsOneWidget);
      expect(
        find.text('Diselenggarakan oleh Panitia Seni Nusantara'),
        findsOneWidget,
      );
      expect(find.textContaining('5 Des 2026'), findsOneWidget);
      expect(find.textContaining('19:00 - 22:00'), findsOneWidget);
      expect(find.text('Padang'), findsOneWidget);
      // Event tanpa poster tetap memakai banner alternatif bergradasi.
      expect(
        find.byKey(const Key('public-event-hero-fallback')),
        findsOneWidget,
      );

      // Deskripsi dan kategori tiket berada di bawah lipatan layar ponsel.
      await _scrollTo(
        tester,
        find.text('Konser musik tahunan bersama musisi nasional.'),
      );
      expect(
        find.text('Konser musik tahunan bersama musisi nasional.'),
        findsOneWidget,
      );
      await _scrollTo(tester, find.byKey(const Key('public-ticket-tt-1')));
      expect(find.text('Kategori tiket'), findsOneWidget);
      expect(find.byKey(const Key('public-ticket-tt-1')), findsOneWidget);
    });

    testWidgets('banner memakai poster event tanpa error', (tester) async {
      await _pump(
        tester,
        data: _data(
          event: _event(posterUrl: 'https://example.test/poster.jpg'),
        ),
      );

      // Gambar jaringan gagal dimuat pada test; banner tetap tampil tanpa
      // melempar error ke UI.
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('public-event-content')), findsOneWidget);
    });

    testWidgets('kontak panitia tampil dengan aksi email & WhatsApp', (
      tester,
    ) async {
      await _pump(tester);
      await _scrollTo(
        tester,
        find.byKey(const Key('public-event-contact-card')),
      );

      expect(
        find.byKey(const Key('public-event-contact-card')),
        findsOneWidget,
      );
      expect(find.text('Kontak panitia'), findsOneWidget);
      expect(find.text('panitia@example.com'), findsOneWidget);
      expect(find.text('+6281234567890'), findsOneWidget);
      expect(
        find.byKey(const Key('public-event-contact-email-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-event-contact-whatsapp-0')),
        findsOneWidget,
      );
    });

    testWidgets('kontak panitia disembunyikan bila data tidak tersedia', (
      tester,
    ) async {
      await _pump(tester, data: _data(event: _event(contactInfo: null)));
      await _scrollTo(tester, find.byKey(const Key('public-ticket-tt-1')));

      expect(find.byKey(const Key('public-event-contact-card')), findsNothing);
      expect(find.text('Kontak panitia'), findsNothing);
    });

    testWidgets('kontak tanpa email hanya menampilkan WhatsApp', (
      tester,
    ) async {
      await _pump(
        tester,
        data: _data(event: _event(contactInfo: '0813-1111-2222')),
      );
      await _scrollTo(
        tester,
        find.byKey(const Key('public-event-contact-card')),
      );

      expect(
        find.byKey(const Key('public-event-contact-whatsapp-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-event-contact-email-0')),
        findsNothing,
      );
      expect(find.text('+6281311112222'), findsOneWidget);
    });

    testWidgets('kontak berupa keterangan tetap ditampilkan sebagai catatan', (
      tester,
    ) async {
      await _pump(
        tester,
        data: _data(
          event: _event(
            contactInfo: 'Panitia di loket A, Senin-Jumat 09.00-17.00',
          ),
        ),
      );
      await _scrollTo(
        tester,
        find.byKey(const Key('public-event-contact-card')),
      );

      expect(find.textContaining('Panitia di loket A'), findsOneWidget);
      expect(
        find.byKey(const Key('public-event-contact-whatsapp-0')),
        findsNothing,
      );
    });

    testWidgets('tombol daftar membuka formulir pendaftaran', (tester) async {
      final log = await _pump(tester);

      final button = find.byKey(const Key('public-event-register-button'));
      expect(button, findsOneWidget);
      expect(find.text('Daftar Sekarang'), findsOneWidget);

      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(log.pushed, contains(AppRoutes.publicEventRegisterPath('evt-1')));
      expect(find.text('Formulir Pendaftaran'), findsOneWidget);
    });

    testWidgets('tombol daftar rata kanan di bottom bar pada layar ponsel umum', (
      tester,
    ) async {
      await _pump(tester, size: const Size(390, 844));

      final buttonRect = tester.getRect(
        find.byKey(const Key('public-event-register-button')),
      );
      // Padding horizontal bottom bar pada lebar >= 380 adalah 20 px, sehingga
      // sisi kanan tombol menempel pada tepi kanan area konten (390 - 20 = 370).
      expect(buttonRect.right, closeTo(370, 1.0));
    });

    testWidgets('tombol daftar nonaktif saat tidak ada tiket tersedia', (
      tester,
    ) async {
      await _pump(
        tester,
        data: _data(tickets: <TicketTypeModel>[_ticket(quota: 0)]),
      );
      await _scrollTo(tester, find.byKey(const Key('public-ticket-tt-1')));

      expect(find.text('Tiket tidak tersedia'), findsOneWidget);
      expect(
        find.textContaining('Semua kategori sedang tidak dapat dipesan'),
        findsOneWidget,
      );
      final button = tester.widget<ElevatedButton>(
        find.byKey(const Key('public-event-register-button')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('acara online menampilkan keterangan daring', (tester) async {
      await _pump(
        tester,
        data: _data(
          event: _event(
            eventType: 'online',
            location: null,
            onlineUrl: 'https://meet.example.test/abc',
          ),
        ),
      );
      await _scrollTo(tester, find.text('Acara online'));

      expect(find.text('Acara online'), findsOneWidget);
      expect(find.textContaining('meet.example.test'), findsOneWidget);
    });

    testWidgets('menampilkan kategori tiket kosong tanpa error', (
      tester,
    ) async {
      await _pump(tester, data: _data(tickets: const <TicketTypeModel>[]));
      await _scrollTo(
        tester,
        find.byKey(const Key('public-event-empty-tickets')),
      );

      expect(
        find.byKey(const Key('public-event-empty-tickets')),
        findsOneWidget,
      );
      expect(find.text('Tiket tidak tersedia'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Responsivitas halaman awal pendaftaran', () {
    const sizes = <Size>[
      Size(320, 640), // ponsel kecil
      Size(390, 844), // ponsel umum
      Size(768, 1024), // tablet
      Size(1440, 900), // desktop
    ];

    for (final size in sizes) {
      testWidgets('tanpa overflow pada $size', (tester) async {
        await _pump(tester, size: size);

        expect(find.byKey(const Key('public-event-content')), findsOneWidget);
        expect(find.text('Konser Musik Nusantara'), findsOneWidget);
        expect(
          find.byKey(const Key('public-event-register-button')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
