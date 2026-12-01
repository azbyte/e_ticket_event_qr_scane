/// Regresi fitur "Daftar Peserta" pada halaman Detail Event.
///
/// Menguji daftar 3 peserta teratas, pencarian yang mencakup seluruh peserta,
/// unduhan CSV, empty state, penanganan error, serta responsivitas tata letak.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/events/widgets/organizer_registered_attendees_section.dart';
import 'package:e_ticket_event_qr_scane/models/event/attendee_field_definition.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_operations/event_registration_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Service palsu: meniru kontrak backend tanpa jaringan.
class _FakeRegistrationService extends EventRegistrationService {
  _FakeRegistrationService({
    this.all = const <EventRegistration>[],
    this.attendeeFields = const <AttendeeFieldDefinition>[],
    this.listError,
    this.exportError,
  }) : super(client: MockClient((_) async => http.Response('{}', 200)));

  /// Seluruh peserta "di server"; pemfilteran dilakukan seperti backend.
  final List<EventRegistration> all;
  final List<AttendeeFieldDefinition> attendeeFields;
  final Object? listError;
  final Object? exportError;

  String? lastSearch;
  int? lastLimit;
  int exportCalls = 0;

  @override
  Future<EventRegistrationPage> list(
    String eventId, {
    String search = '',
    int? limit,
    String order = 'registration',
  }) async {
    lastSearch = search;
    lastLimit = limit;
    final error = listError;
    if (error != null) throw error;
    final term = search.trim().toLowerCase();
    final matched = term.isEmpty
        ? all
        : all
              .where(
                (item) =>
                    item.name.toLowerCase().contains(term) ||
                    item.email.toLowerCase().contains(term),
              )
              .toList();
    return EventRegistrationPage(
      registrations: limit == null
          ? matched
          : matched.take(limit).toList(growable: false),
      totalCount: matched.length,
      isFreeEvent: false,
      attendeeFields: attendeeFields,
    );
  }

  @override
  Future<EventRegistrationCsv> exportCsv(String eventId) async {
    exportCalls += 1;
    final error = exportError;
    if (error != null) throw error;
    return EventRegistrationCsv(
      fileName: 'data_peserta_konser_musik.csv',
      content: '\uFEFFNo,Nama Lengkap,Email,Waktu Pembayaran,Waktu Selesai Pembayaran\n1,Budi,budi@example.com,,',
      rowCount: all.length,
    );
  }
}

EventRegistration _reg({
  required String number,
  required String name,
  required String email,
  String ticket = 'Reguler',
  double price = 50000,
  String status = 'PAID',
  DateTime? registeredAt,
  DateTime? paymentStartedAt,
  DateTime? paidAt,
  Map<String, dynamic> customFields = const <String, dynamic>{},
}) => EventRegistration(
  registrationNumber: number,
  name: name,
  email: email,
  phone: '081234567890',
  customFields: customFields,
  ticketType: ticket,
  ticketPrice: price,
  paymentStatus: status,
  registeredAt: registeredAt ?? DateTime(2026, 11, 20, 10),
  paymentStartedAt: paymentStartedAt ?? DateTime(2026, 11, 20, 10, 2),
  paidAt: paidAt ?? (status == 'PAID' ? DateTime(2026, 11, 20, 10, 5) : null),
);

/// Empat peserta sintetis untuk pengujian daftar.
List<EventRegistration> _participants() => <EventRegistration>[
  _reg(
    number: 'ORD-4',
    name: 'Dewi Lestari',
    email: 'dewi@example.com',
    customFields: const <String, dynamic>{
      'nim': '12345',
      'organization': 'Kampus A',
      'legacy_field': 'Data lama',
    },
    registeredAt: DateTime(2026, 11, 23, 9),
  ),
  _reg(
    number: 'ORD-3',
    name: 'Citra Dewi',
    email: 'citra@example.com',
    registeredAt: DateTime(2026, 11, 22, 9),
  ),
  _reg(
    number: 'ORD-2',
    name: 'Budi Santoso',
    email: 'budi@example.com',
    ticket: 'VIP',
    price: 150000,
    registeredAt: DateTime(2026, 11, 21, 9),
  ),
  _reg(
    number: 'ORD-1',
    name: 'Ahmad Dhani',
    email: 'ahmad@example.com',
    registeredAt: DateTime(2026, 11, 20, 9),
  ),
];

Future<void> _pump(
  WidgetTester tester,
  EventRegistrationService service, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  // Clipboard adalah platform channel; tanpa handler bawaan pemanggilannya
  // menggantung sehingga status tombol unduh tidak pernah selesai pada uji.
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (_) async => null,
  );
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: OrganizerRegisteredAttendeesSection(
            eventId: 'evt-1',
            service: service,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('Daftar peserta', () {
    testWidgets('menampilkan maksimal 3 peserta + jumlah total', (
      tester,
    ) async {
      final service = _FakeRegistrationService(all: _participants());
      await _pump(tester, service);

      // Judul bagian, pencarian, dan tombol unduh tersedia.
      expect(find.text('Daftar Peserta'), findsOneWidget);
      expect(
        find.byKey(const Key('event-registered-attendees-search')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('event-registered-attendees-download')),
        findsOneWidget,
      );

      // Hanya 3 baris dirender walau total peserta 4.
      expect(service.lastLimit, 3);
      expect(
        find.byKey(const Key('registered-attendee-row-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('registered-attendee-row-3')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('registered-attendee-row-4')), findsNothing);
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('event-registered-attendees-count')),
            )
            .data,
        '4 peserta',
      );

      // Informasi peserta: nama, email, kategori tiket, waktu pendaftaran.
      expect(find.text('Dewi Lestari'), findsOneWidget);
      expect(find.text('dewi@example.com'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('registered-attendee-ticket-1')))
            .data,
        'Reguler',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('registered-attendee-time-1')))
            .data,
        contains('Waktu pendaftaran: 23 Nov 2026'),
      );
      expect(
        find.byKey(const Key('registered-attendee-payment-status-1')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('registered-attendee-payment-started-1')),
            )
            .data,
        contains('Waktu pembayaran: 20 Nov 2026'),
      );
    });

    testWidgets('menampilkan status pending dan waktu pembayaran kosong', (
      tester,
    ) async {
      final service = _FakeRegistrationService(
        all: [
          _reg(
            number: 'ORD-1',
            name: 'Bima',
            email: 'bima@example.com',
            status: 'PENDING',
            paidAt: null,
          ),
        ],
      );
      await _pump(tester, service);

      expect(find.text('Menunggu pembayaran'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('registered-attendee-payment-completed-1')),
            )
            .data,
        'Waktu selesai: -',
      );
    });

    testWidgets('menampilkan field terkonfigurasi dan jawaban lama', (
      tester,
    ) async {
      final service = _FakeRegistrationService(
        all: _participants(),
        attendeeFields: const <AttendeeFieldDefinition>[
          AttendeeFieldDefinition(key: 'name', label: 'Nama lengkap'),
          AttendeeFieldDefinition(key: 'email', label: 'Email'),
          AttendeeFieldDefinition(key: 'nim', label: 'NIM'),
          AttendeeFieldDefinition(key: 'organization', label: 'Instansi'),
        ],
      );
      await _pump(tester, service);

      final fields = tester.widget<Text>(
        find.byKey(const Key('registered-attendee-fields-1')),
      );
      expect(fields.data, contains('NIM: 12345'));
      expect(fields.data, contains('Instansi: Kampus A'));
      expect(fields.data, contains('legacy_field: Data lama'));
      expect(fields.data, contains('Nomor telepon: 081234567890'));
    });

    testWidgets('pencarian mengirim kata kunci ke server, bukan filter lokal', (
      tester,
    ) async {
      final service = _FakeRegistrationService(all: _participants());
      await _pump(tester, service);

      await tester.enterText(
        find.byKey(const Key('event-registered-attendees-search')),
        'budi',
      );
      // Debounce 350 ms lalu permintaan dikirim.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 50));

      // Kata kunci diteruskan ke server dan batas hasil diperbesar sehingga
      // pencarian mencakup seluruh peserta, bukan hanya 3 yang tampil.
      expect(service.lastSearch, 'budi');
      expect(service.lastLimit, 50);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('event-registered-attendees-count')),
            )
            .data,
        '1 cocok',
      );
    });

    testWidgets('pencarian tanpa hasil menampilkan pesan jelas', (
      tester,
    ) async {
      final service = _FakeRegistrationService(all: _participants());
      await _pump(tester, service);

      await tester.enterText(
        find.byKey(const Key('event-registered-attendees-search')),
        'tidakada',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.byKey(const Key('event-registered-attendees-empty')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Tidak ada peserta yang cocok'),
        findsOneWidget,
      );
    });
  });

  group('Unduh data peserta', () {
    testWidgets('mengunduh CSV seluruh peserta dan memberi notifikasi', (
      tester,
    ) async {
      final service = _FakeRegistrationService(all: _participants());
      await _pump(tester, service);

      await tester.tap(
        find.byKey(const Key('event-registered-attendees-download')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Satu permintaan ekspor; isi CSV berasal dari server (bukan data layar).
      expect(service.exportCalls, 1);
      // Notifikasi keberhasilan menyebut nama berkas dan jumlah peserta.
      expect(
        find.textContaining('data_peserta_konser_musik.csv'),
        findsOneWidget,
      );
      expect(find.textContaining('4 peserta'), findsWidgets);
    });

    testWidgets('kegagalan unduh ditampilkan sebagai pesan error', (
      tester,
    ) async {
      final service = _FakeRegistrationService(
        all: _participants(),
        exportError: Exception('Akses ditolak untuk ekspor peserta acara ini.'),
      );
      await _pump(tester, service);

      await tester.tap(
        find.byKey(const Key('event-registered-attendees-download')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.textContaining('Akses ditolak untuk ekspor peserta acara ini.'),
        findsOneWidget,
      );
      // Tombol kembali aktif agar pengguna dapat mencoba lagi.
      final button = tester.widget<ButtonStyleButton>(
        find.byKey(const Key('event-registered-attendees-download')),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('tombol unduh nonaktif saat belum ada peserta', (tester) async {
      final service = _FakeRegistrationService();
      await _pump(tester, service);

      expect(
        find.byKey(const Key('event-registered-attendees-empty')),
        findsOneWidget,
      );
      final button = tester.widget<ButtonStyleButton>(
        find.byKey(const Key('event-registered-attendees-download')),
      );
      expect(button.onPressed, isNull);

      // Tidak ada permintaan ekspor saat tombol nonaktif.
      await tester.tap(
        find.byKey(const Key('event-registered-attendees-download')),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(service.exportCalls, 0);
    });
  });

  group('Penanganan kegagalan muat', () {
    testWidgets('menampilkan error + tombol coba lagi', (tester) async {
      final service = _FakeRegistrationService(
        listError: Exception('Gagal memuat data peserta (403).'),
      );
      await _pump(tester, service);

      expect(
        find.byKey(const Key('event-registered-attendees-error')),
        findsOneWidget,
      );
      expect(find.textContaining('Gagal memuat data peserta'), findsOneWidget);
      expect(
        find.byKey(const Key('event-registered-attendees-retry')),
        findsOneWidget,
      );
    });
  });

  group('Responsivitas', () {
    const sizes = <Size>[
      Size(320, 640), // ponsel kecil
      Size(390, 844), // ponsel umum
      Size(768, 1024), // tablet
      Size(1440, 900), // desktop
    ];

    for (final size in sizes) {
      testWidgets('tidak overflow pada $size', (tester) async {
        final service = _FakeRegistrationService(all: _participants());
        await _pump(tester, service, size: size);

        expect(find.text('Daftar Peserta'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Pencarian + unduh juga aman pada ukuran tersebut.
        await tester.enterText(
          find.byKey(const Key('event-registered-attendees-search')),
          'dewi',
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
