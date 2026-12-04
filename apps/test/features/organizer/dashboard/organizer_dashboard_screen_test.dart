import 'dart:async';

import 'package:e_ticket_event_qr_scane/core/config/app_config.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/screens/organizer_dashboard_screen.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/shell/organizer_page_background.dart';
import 'package:e_ticket_event_qr_scane/models/event/event_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_contract.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_repository.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_shell/organizer_shell_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Repository palsu: mengembalikan data yang sudah disiapkan tanpa jaringan.
///
/// Hanya tiga metode yang dipakai dashboard (daftar event, ringkasan, overview)
/// yang diimplementasikan; sisanya memakai `noSuchMethod` dan tidak pernah
/// dipanggil pada pengujian ini.
class _FakeRepository implements OrganizerEventRepository {
  _FakeRepository({
    this.events = const <EventModel>[],
    this.summaries = const <String, OrganizerEventSummary>{},
    this.dashboardOverview = const OrganizerOverview(),
    this.failFirstEventLoad = false,
  });

  final List<EventModel> events;
  final Map<String, OrganizerEventSummary> summaries;
  final OrganizerOverview dashboardOverview;
  final bool failFirstEventLoad;
  int listEventsCalls = 0;
  int eventSummariesCalls = 0;
  int overviewCalls = 0;

  @override
  Future<List<EventModel>> listEvents({
    required String ownerId,
    String search = '',
    OrganizerEventFilter filter = OrganizerEventFilter.all,
  }) async {
    listEventsCalls += 1;
    if (failFirstEventLoad && listEventsCalls == 1) {
      throw Exception('temporary failure');
    }
    return events;
  }

  @override
  Future<Map<String, OrganizerEventSummary>> eventSummaries({
    required String ownerId,
  }) async {
    eventSummariesCalls += 1;
    return summaries;
  }

  @override
  Future<OrganizerOverview> overview({required String ownerId}) async {
    overviewCalls += 1;
    return dashboardOverview;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _HangingFirstRequestRepository extends _FakeRepository {
  _HangingFirstRequestRepository({
    required super.events,
    required super.summaries,
  });

  final firstEvents = Completer<List<EventModel>>();
  final firstSummaries = Completer<Map<String, OrganizerEventSummary>>();

  @override
  Future<List<EventModel>> listEvents({
    required String ownerId,
    String search = '',
    OrganizerEventFilter filter = OrganizerEventFilter.all,
  }) {
    listEventsCalls += 1;
    return listEventsCalls == 1
        ? firstEvents.future
        : Future<List<EventModel>>.value(events);
  }

  @override
  Future<Map<String, OrganizerEventSummary>> eventSummaries({
    required String ownerId,
  }) {
    eventSummariesCalls += 1;
    return eventSummariesCalls == 1
        ? firstSummaries.future
        : Future<Map<String, OrganizerEventSummary>>.value(summaries);
  }
}

class _FakeAuthService extends AuthService {
  _FakeAuthService({this.userName = 'Rina'});

  final String userName;

  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'user-organizer-1',
    'name': userName,
    'email': 'rina@example.com',
    'username': 'rina',
    'role': 'organizer',
  };

  @override
  Future<void> logout() async {}
}

EventModel _event({
  String id = 'evt-1',
  String title = 'Konser Musik',
  String category = 'Musik',
  String status = OrganizerEventStatus.published,
  String eventType = OrganizerEventFormat.offline,
  String? location = 'Padang',
}) {
  return EventModel(
    id: id,
    organizerId: 'user-organizer-1',
    title: title,
    category: category,
    startDateTime: DateTime(2026, 12, 5, 19),
    endDateTime: DateTime(2026, 12, 5, 22),
    eventType: eventType,
    location: location,
    status: status,
  );
}

Widget _app({required _FakeRepository repository, String userName = 'Rina'}) {
  return ChangeNotifierProvider<AuthProvider>(
    // `restoreSession` memakai `_FakeAuthService.me()` sehingga nama pengguna
    // pada sapaan terisi tanpa memanggil backend.
    create: (_) =>
        AuthProvider(_FakeAuthService(userName: userName))..restoreSession(),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: OrganizerDashboardScreen(
        dashboardService: OrganizerShellService.forRepository(repository),
      ),
    ),
  );
}

/// Merender dashboard pada ukuran layar tertentu.
Future<void> _pumpDashboard(
  WidgetTester tester, {
  required _FakeRepository repository,
  Size size = const Size(390, 844),
  String userName = 'Rina',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_app(repository: repository, userName: userName));
  await tester.pumpAndSettle();
}

/// Label menu navigasi yang **terlihat** oleh pengguna.
///
/// `NavigationBar` dengan [NavigationDestinationLabelBehavior.alwaysHide]
/// tetap menyisakan widget label di pohon widget demi aksesibilitas, tetapi
/// membungkusnya dengan `FadeTransition` beropasitas 0 sehingga tidak tampil.
/// Helper ini memeriksa rantai `FadeTransition` di atas setiap label dan
/// mengembalikan teks yang opasitas efektifnya masih > 0 (yaitu yang benar-
/// benar terlihat).
List<String> _visibleNavLabels(WidgetTester tester) {
  final finder = find.descendant(
    of: find.byType(NavigationBar),
    matching: find.byType(Text),
  );
  final visible = <String>[];
  for (final element in finder.evaluate()) {
    final text = element.widget as Text;
    final fades = find
        .ancestor(
          of: find.byWidget(text),
          matching: find.byType(FadeTransition),
        )
        .evaluate()
        .map((ancestor) => (ancestor.widget as FadeTransition).opacity.value);
    if (fades.every((opacity) => opacity > 0)) {
      visible.add(text.data ?? '');
    }
  }
  return visible;
}

void main() {
  final repository = _FakeRepository(
    events: <EventModel>[
      _event(id: 'evt-1', title: 'FINIXIX', category: 'Pameran'),
      _event(id: 'evt-2', title: 'Konser Musik'),
    ],
    summaries: <String, OrganizerEventSummary>{
      'evt-1': const OrganizerEventSummary(
        eventId: 'evt-1',
        status: OrganizerEventStatus.published,
        ticketsSold: 4,
        participants: 4,
      ),
      'evt-2': const OrganizerEventSummary(
        eventId: 'evt-2',
        status: OrganizerEventStatus.published,
        ticketsSold: 7,
        participants: 7,
      ),
    },
    dashboardOverview: OrganizerOverview(
      publishedCount: 2,
      ticketsSold: 11,
      participants: 11,
      recentEvents: <EventModel>[
        _event(id: 'evt-1', title: 'FINIXIX', category: 'Pameran'),
        _event(id: 'evt-2', title: 'Konser Musik'),
      ],
    ),
  );

  test(
    'dashboard aggregates all event summaries without overview request',
    () async {
      final metricsRepository = _FakeRepository(
        events: <EventModel>[
          _event(id: 'evt-published'),
          _event(id: 'evt-draft', status: OrganizerEventStatus.draft),
        ],
        summaries: const <String, OrganizerEventSummary>{
          'evt-published': OrganizerEventSummary(
            eventId: 'evt-published',
            status: OrganizerEventStatus.published,
            ticketsSold: 3,
            pendingOrders: 2,
            participants: 3,
            checkedIn: 1,
            grossSales: 15000,
          ),
          'evt-draft': OrganizerEventSummary(
            eventId: 'evt-draft',
            status: OrganizerEventStatus.draft,
            ticketsSold: 2,
            participants: 1,
            checkedIn: 1,
            grossSales: 5000,
          ),
        },
      );

      final metrics = await OrganizerShellService.forRepository(
        metricsRepository,
      ).getDashboardMetrics('user-organizer-1');

      expect(metrics.totalEvents, 2);
      expect(metrics.draftEvents, 1);
      expect(metrics.publishedEvents, 1);
      expect(metrics.totalTicketsSold, 5);
      expect(metrics.pendingOrders, 2);
      expect(metrics.totalParticipants, 4);
      expect(metrics.attendeesCheckedIn, 2);
      expect(metrics.grossSales, 20000);
      expect(metrics.checkInRate, 0.5);
      expect(metricsRepository.overviewCalls, 0);
    },
  );

  testWidgets('menampilkan app bar, sapaan, heading, dan daftar acara', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    // App bar tetap berjudul Dashboard dengan notifikasi. Tombol refresh manual
    // sudah dihapus dari UI (data dimuat otomatis + pull-to-refresh).
    expect(find.text('Dashboard'), findsWidgets);
    expect(find.byKey(const Key('dashboard-refresh-button')), findsNothing);
    expect(find.byTooltip('Segarkan'), findsNothing);
    expect(find.byTooltip('Notifikasi'), findsOneWidget);

    // Sapaan memakai nama pengguna dan deskripsi sesuai spesifikasi.
    expect(find.textContaining('Halo, Rina'), findsOneWidget);
    expect(
      find.textContaining('Kelola event, tiket, dan check-in'),
      findsOneWidget,
    );

    // Heading daftar acara + kolom pencarian. Tautan "Lihat semua" sudah
    // dihapus dari Dashboard sesuai permintaan penyempurnaan UI.
    expect(find.text('Event Milik Saya'), findsOneWidget);
    expect(find.text('Lihat semua'), findsNothing);
    expect(find.byKey(const Key('dashboard-open-event-list')), findsNothing);
    expect(find.byKey(const Key('dashboard-event-search')), findsOneWidget);

    // Kartu acara: nama, status, tanggal, lokasi, jumlah, dan tombol Kelola.
    expect(find.text('FINIXIX'), findsOneWidget);
    expect(find.text('Konser Musik'), findsOneWidget);
    expect(find.text('Pameran'), findsOneWidget);
    expect(find.text('5 Des 2026'), findsNWidgets(2));
    expect(find.text('Padang'), findsNWidgets(2));
    expect(find.text('4 tiket'), findsOneWidget);
    expect(find.text('7 peserta'), findsOneWidget);
    expect(find.text('Kelola'), findsNWidgets(2));
    expect(find.text('Dipublikasikan'), findsNWidgets(2));

    expect(repository.listEventsCalls, 1);
    expect(repository.eventSummariesCalls, 1);
    expect(repository.overviewCalls, 0);

    // Tombol Tambah Acara tampil sebagai extended FAB berlabel.
    expect(find.byKey(const Key('dashboard-create-event-fab')), findsOneWidget);
    expect(find.text('Tambah Acara'), findsOneWidget);
  });

  testWidgets('gagal memuat berhenti dan tombol coba lagi memulihkan data', (
    tester,
  ) async {
    final retryRepository = _FakeRepository(
      events: <EventModel>[_event(title: 'Event setelah retry')],
      failFirstEventLoad: true,
    );

    await tester.pumpWidget(_app(repository: retryRepository));
    await tester.pumpAndSettle();

    expect(find.text('Exception: temporary failure'), findsOneWidget);
    expect(find.text('Memuat event Anda...'), findsNothing);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(find.text('Event setelah retry'), findsOneWidget);
    expect(retryRepository.listEventsCalls, 2);
    expect(retryRepository.eventSummariesCalls, 2);
    expect(retryRepository.overviewCalls, 0);
  });

  testWidgets(
    'timeout menghentikan loading dan respons lama tidak menimpa retry',
    (tester) async {
      final retryRepository = _HangingFirstRequestRepository(
        events: <EventModel>[_event(title: 'Event setelah timeout')],
        summaries: const <String, OrganizerEventSummary>{
          'evt-1': OrganizerEventSummary(
            eventId: 'evt-1',
            status: OrganizerEventStatus.published,
            ticketsSold: 1,
            participants: 1,
          ),
        },
      );

      await tester.pumpWidget(_app(repository: retryRepository));
      await tester.pump();
      expect(find.text('Memuat event Anda...'), findsOneWidget);

      await tester.pump(Duration(seconds: AppConfig.receiveTimeoutSeconds));
      expect(
        find.text(
          'Pemuatan dashboard melewati batas waktu. Periksa koneksi lalu coba lagi.',
        ),
        findsOneWidget,
      );
      expect(find.text('Memuat event Anda...'), findsNothing);

      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('Event setelah timeout'), findsOneWidget);

      retryRepository.firstEvents.complete(<EventModel>[
        _event(id: 'evt-stale', title: 'Respons lama'),
      ]);
      retryRepository.firstSummaries.complete(
        const <String, OrganizerEventSummary>{},
      );
      await tester.pump();

      expect(find.text('Event setelah timeout'), findsOneWidget);
      expect(find.text('Respons lama'), findsNothing);
      expect(retryRepository.listEventsCalls, 2);
      expect(retryRepository.eventSummariesCalls, 2);
      expect(retryRepository.overviewCalls, 0);
    },
  );

  testWidgets('bottom navigation Dashboard, Scan QR, dan Profil tersedia', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    expect(find.byType(NavigationBar), findsOneWidget);
    final nav = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(nav.selectedIndex, 0);
    expect(nav.destinations.length, 3);
    // Hanya ikon yang tampil: label selalu disembunyikan sehingga tidak ada
    // satu pun teks yang terlihat di dalam navigasi.
    expect(nav.labelBehavior, NavigationDestinationLabelBehavior.alwaysHide);
    expect(_visibleNavLabels(tester), isEmpty);
    expect(find.byIcon(Icons.qr_code_scanner_outlined), findsOneWidget);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
  });

  testWidgets('tanpa event menampilkan empty state dan FAB tetap ada', (
    tester,
  ) async {
    await _pumpDashboard(
      tester,
      repository: _FakeRepository(dashboardOverview: const OrganizerOverview()),
    );

    expect(find.byKey(const Key('dashboard-events-empty')), findsOneWidget);
    expect(find.text('Belum ada event'), findsOneWidget);
    expect(find.byKey(const Key('dashboard-create-event-fab')), findsOneWidget);
  });

  testWidgets('daftar menyisakan ruang bawah agar FAB tidak menutupi kartu', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final listView = tester.widget<ListView>(find.byType(ListView).first);
    final padding = listView.padding as EdgeInsets?;
    expect(padding, isNotNull);
    // FAB setinggi ~52 dp; ruang bawah daftar harus lebih besar darinya.
    expect(padding!.bottom, greaterThan(52));

    // FAB berada di atas bottom navigation, bukan menutupinya.
    final fabRect = tester.getRect(
      find.byKey(const Key('dashboard-create-event-fab')),
    );
    final navRect = tester.getRect(find.byType(NavigationBar));
    expect(fabRect.bottom, lessThanOrEqualTo(navRect.top));
  });

  testWidgets('tidak overflow pada berbagai ukuran layar', (tester) async {
    const sizes = <Size>[
      Size(320, 568), // ponsel kecil
      Size(360, 640), // ponsel umum
      Size(390, 844), // ponsel tinggi
      Size(412, 915), // ponsel besar
      Size(768, 1024), // tablet portrait
      Size(1024, 768), // tablet landscape
      Size(1440, 900), // web desktop
      Size(844, 390), // ponsel landscape
    ];
    for (final size in sizes) {
      await _pumpDashboard(tester, repository: repository, size: size);
      expect(tester.takeException(), isNull, reason: 'Ukuran $size');

      // Kartu terakhir tetap dapat dicapai dengan scroll.
      final lastCard = find.byKey(const Key('dashboard-event-evt-2'));
      await tester.scrollUntilVisible(
        lastCard,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Scroll $size');
    }
  });

  testWidgets('layar pendek memakai tombol inline, bukan FAB', (tester) async {
    // Ponsel landscape: FAB akan menutupi heading/kartu, jadi tombol dibuat
    // inline di dekat heading sesuai spesifikasi desain.
    await _pumpDashboard(
      tester,
      repository: repository,
      size: const Size(844, 390),
    );

    expect(find.byKey(const Key('dashboard-create-event-fab')), findsNothing);
    final inline = find.byKey(const Key('dashboard-create-event-inline'));
    expect(inline, findsOneWidget);
    expect(find.text('Tambah Acara'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tombol inline tidak menutupi judul seksi.
    final inlineRect = tester.getRect(inline);
    final headingRect = tester.getRect(find.text('Event Milik Saya'));
    expect(inlineRect.top, greaterThanOrEqualTo(headingRect.bottom));
  });

  testWidgets('layout tetap aman saat ukuran teks diperbesar', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Ukuran teks sistem 1.3 dipertahankan bersama MediaQuery view yang asli
    // (bukan MediaQueryData kosong) agar layout diuji pada ukuran layar nyata.
    await tester.pumpWidget(
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.3)),
          child: _app(repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('identitas E Ticket tampil di AppBar dashboard', (tester) async {
    await _pumpDashboard(tester, repository: repository);

    // Wordmark `E Ticket.` berada pada AppBar (bukan header login) dan tidak
    // menggantikan judul tab pada bottom navigation.
    expect(find.byKey(const Key('organizer-brand-wordmark')), findsOneWidget);
    expect(find.text('E Ticket.'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);

    // Wordmark berada di area AppBar (atas layar), bukan di dalam kartu.
    final wordmarkRect = tester.getRect(
      find.byKey(const Key('organizer-brand-wordmark')),
    );
    final greetingRect = tester.getRect(
      find.byKey(const Key('dashboard-greeting')),
    );
    expect(wordmarkRect.bottom, lessThan(greetingRect.top));
  });

  testWidgets('header dashboard tanpa garis pemisah dan tanpa background ikon', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    // Garis bawah 1 dp dari tema global ditimpa agar header (wordmark dan ikon
    // notifikasi) menyatu dengan latar halaman di bawahnya.
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.shape, isA<Border>());
    expect((appBar.shape! as Border).bottom, BorderSide.none);

    // Ikon notifikasi tampil langsung di atas latar halaman: tanpa lingkaran
    // putih dan tanpa elevasi, tetapi area sentuh tetap 44 dp.
    final bellFinder = find.widgetWithIcon(
      IconButton,
      Icons.notifications_outlined,
    );
    expect(bellFinder, findsOneWidget);
    final bell = tester.widget<IconButton>(bellFinder);
    expect(
      bell.style?.backgroundColor?.resolve(<WidgetState>{}),
      Colors.transparent,
    );
    expect(bell.style?.elevation?.resolve(<WidgetState>{}), 0);
    expect(tester.getSize(bellFinder), const Size(44, 44));
  });

  testWidgets('tombol Kelola lebih kecil dan tepat di tengah area footer', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final cardFinder = find.byKey(const Key('dashboard-event-evt-1'));
    final cardRect = tester.getRect(cardFinder);
    final pillRect = tester.getRect(
      find.byKey(const Key('dashboard-event-manage-pill')).first,
    );
    final dividerRect = tester.getRect(
      find.descendant(of: cardFinder, matching: find.byType(Divider)).first,
    );

    // Pill terlihat 30 dp (sebelumnya 32 dp).
    expect(pillRect.height, 30);

    // Jarak pill ke divider sama dengan jarak pill ke tepi bawah kartu.
    expect(
      (pillRect.top - dividerRect.bottom).round(),
      (cardRect.bottom - pillRect.bottom).round(),
    );

    // Area sentuh tetap 44 dp agar nyaman di perangkat mobile.
    expect(
      tester
          .getSize(find.byKey(const Key('dashboard-event-manage')).first)
          .height,
      44,
    );
  });

  testWidgets('badge publikasi berada di kanan baris tanggal', (tester) async {
    await _pumpDashboard(tester, repository: repository);

    final cardRect = tester.getRect(
      find.byKey(const Key('dashboard-event-evt-1')),
    );
    final badgeRect = tester.getRect(find.text('Dipublikasikan').first);
    final dateRect = tester.getRect(find.text('5 Des 2026').first);

    // Nama acara tampil di dalam header kartu (sesuai referensi), sedangkan
    // badge publikasi berada di sisi kanan baris tanggal/lokasi.
    final titleRect = tester.getRect(find.text('FINIXIX'));
    expect(titleRect.top, lessThan(cardRect.top + 92));
    expect(badgeRect.center.dx, greaterThan(cardRect.center.dx));
    // Badge tidak melewati padding kanan kartu.
    expect(badgeRect.right, lessThanOrEqualTo(cardRect.right));
    // Badge sejajar dengan baris tanggal (bukan di bawahnya).
    expect(badgeRect.top, lessThan(dateRect.bottom));
    expect(badgeRect.bottom, greaterThan(dateRect.top));
  });

  testWidgets('tombol Kelola di kanan bawah tanpa menabrak metrik', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final cardRect = tester.getRect(
      find.byKey(const Key('dashboard-event-evt-1')),
    );
    final manageRect = tester.getRect(
      find.byKey(const Key('dashboard-event-manage')).first,
    );
    final ticketsRect = tester.getRect(find.text('4 tiket'));
    final participantsRect = tester.getRect(find.text('4 peserta'));

    // Tombol berada di sisi kanan kartu.
    expect(manageRect.center.dx, greaterThan(cardRect.center.dx));
    // Tombol berada di bagian bawah kartu, di bawah tanggal dan lokasi.
    expect(
      manageRect.top,
      greaterThan(tester.getRect(find.text('Padang').first).bottom),
    );

    // Tidak ada tabrakan antara tombol dan informasi jumlah tiket/peserta.
    expect(manageRect.overlaps(ticketsRect), isFalse);
    expect(manageRect.overlaps(participantsRect), isFalse);
  });

  testWidgets('tanggal dan lokasi tersusun vertikal dengan ikon', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final dateRect = tester.getRect(find.text('5 Des 2026').first);
    final locationRect = tester.getRect(find.text('Padang').first);

    // Lokasi berada di bawah tanggal dengan jarak yang konsisten.
    expect(locationRect.top, greaterThan(dateRect.top));
    expect(locationRect.left, dateRect.left);
  });

  testWidgets('bottom navigation memakai lengkung di tepi atas', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final clipPathFinder = find.ancestor(
      of: find.byType(NavigationBar),
      matching: find.byType(ClipPath),
    );
    expect(clipPathFinder, findsOneWidget);

    // Bentuknya bukan kotak dengan border-radius: tepi atas di tengah layar
    // lebih tinggi (y lebih kecil) daripada tepi atas di sisi kiri/kanan.
    final clipper = tester.widget<ClipPath>(clipPathFinder.first).clipper!;
    final path = clipper.getClip(const Size(390, 100));
    expect(path.contains(const Offset(195, 1.5)), isTrue);
    expect(path.contains(const Offset(8, 1.5)), isFalse);

    // Tiga menu tetap sama dan tab aktif tetap Dashboard.
    final nav = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(nav.selectedIndex, 0);
    expect(nav.destinations.length, 3);
    expect(nav.labelBehavior, NavigationDestinationLabelBehavior.alwaysHide);
    expect(_visibleNavLabels(tester), isEmpty);
  });

  testWidgets('ikon bottom navigation berada di tengah area navigasi', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final navRect = tester.getRect(find.byType(NavigationBar));
    // Ikon aktif maupun tidak aktif harus berada tepat di tengah tinggi bar
    // karena tidak ada ruang label yang menggesernya.
    for (final icon in <IconData>[
      Icons.dashboard,
      Icons.qr_code_scanner_outlined,
      Icons.person_outline,
    ]) {
      final rect = tester.getRect(find.byIcon(icon));
      expect(
        rect.center.dy,
        moreOrLessEquals(navRect.center.dy, epsilon: 0.5),
        reason: 'ikon $icon harus terpusat secara vertikal',
      );
    }

    // Tiga ikon tersebar merata secara horizontal.
    final x1 = tester.getRect(find.byIcon(Icons.dashboard)).center.dx;
    final x2 = tester
        .getRect(find.byIcon(Icons.qr_code_scanner_outlined))
        .center
        .dx;
    final x3 = tester.getRect(find.byIcon(Icons.person_outline)).center.dx;
    expect(x2 - x1, moreOrLessEquals(x3 - x2, epsilon: 0.5));
    expect(x2, moreOrLessEquals(navRect.center.dx, epsilon: 0.5));
  });

  testWidgets('ornamen latar ada di belakang konten dan tidak interaktif', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final ornament = find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint &&
          widget.painter is OrganizerPageBackgroundPainter,
    );
    expect(ornament, findsOneWidget);

    // Ornamen dibenamkan lewat `OrganizerPageBackground` di belakang Scaffold
    // dan dibungkus IgnorePointer agar tidak menangkap sentuhan.
    expect(
      find.ancestor(
        of: ornament,
        matching: find.byType(OrganizerPageBackground),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: ornament, matching: find.byType(IgnorePointer)),
      findsWidgets,
    );
  });

  testWidgets('latar header menyatu dengan latar halaman (satu bidang)', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    // Dekorasi latar digambar di belakang Scaffold sehingga menutupi area
    // AppBar juga: tidak ada bidang background terpisah di belakang wordmark
    // dan ikon notifikasi.
    final backgroundRect = tester.getRect(
      find.byType(OrganizerPageBackground).first,
    );
    final scaffoldRect = tester.getRect(find.byType(Scaffold).first);
    expect(backgroundRect.top, lessThanOrEqualTo(scaffoldRect.top));
    expect(backgroundRect.bottom, greaterThanOrEqualTo(scaffoldRect.bottom));

    // AppBar dashboard transparan agar ornamen halaman terlihat menembusnya.
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.backgroundColor, Colors.transparent);
    expect(appBar.elevation, 0);
    expect(appBar.flexibleSpace, isNull);

    // Ornamen latar berada di belakang AppBar pada urutan paint: lapisan
    // pertama Stack pembungkus adalah IgnorePointer berisi dekorasi latar.
    final stackChildren = tester
        .widget<Stack>(find.byType(Stack).first)
        .children;
    expect(stackChildren.first, isA<IgnorePointer>());
    expect(
      (stackChildren.first as IgnorePointer).child,
      isA<OrganizerPageBackground>(),
    );
  });

  testWidgets('FAB tersembunyi saat daftar digulir ke bawah', (tester) async {
    await _pumpDashboard(tester, repository: repository);

    AnimatedOpacity fabOpacity() => tester.widget<AnimatedOpacity>(
      find.ancestor(
        of: find.byKey(const Key('dashboard-create-event-fab')),
        matching: find.byType(AnimatedOpacity),
      ),
    );

    expect(fabOpacity().opacity, 1);

    // Gulir ke bawah: FAB menghilang agar tidak menutupi kartu.
    await tester.drag(find.byType(ListView).first, const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(fabOpacity().opacity, 0);

    // Gulir kembali ke atas: FAB tampil lagi.
    await tester.drag(find.byType(ListView).first, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(fabOpacity().opacity, 1);
  });

  testWidgets('pencarian menyaring event berdasarkan nama lengkap & sebagian', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final searchField = find.byKey(const Key('dashboard-event-search'));
    // Kartu acara dikenali dari key-nya (bukan teks) agar tidak bentrok dengan
    // teks yang sedang diketik pada kolom pencarian.
    final konserCard = find.byKey(const Key('dashboard-event-evt-2'));
    final finixixCard = find.byKey(const Key('dashboard-event-evt-1'));

    // Nama lengkap.
    await tester.enterText(searchField, 'Konser Musik');
    await tester.pumpAndSettle();
    expect(konserCard, findsOneWidget);
    expect(finixixCard, findsNothing);

    // Sebagian nama, tanpa membedakan huruf besar/kecil.
    await tester.enterText(searchField, 'finix');
    await tester.pumpAndSettle();
    expect(finixixCard, findsOneWidget);
    expect(konserCard, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pencarian tanpa hasil menampilkan empty state dan bisa dihapus',
    (tester) async {
      await _pumpDashboard(tester, repository: repository);

      await tester.enterText(
        find.byKey(const Key('dashboard-event-search')),
        'event yang tidak ada',
      );
      await tester.pumpAndSettle();

      // Empty state khusus pencarian (bukan "Belum ada event").
      expect(find.byKey(const Key('dashboard-search-empty')), findsOneWidget);
      expect(find.text('Event tidak ditemukan'), findsOneWidget);
      expect(find.byKey(const Key('dashboard-events-empty')), findsNothing);

      // Tombol hapus mengembalikan seluruh event.
      await tester.tap(find.byKey(const Key('dashboard-search-reset')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('dashboard-search-empty')), findsNothing);
      expect(find.text('FINIXIX'), findsOneWidget);
      expect(find.text('Konser Musik'), findsOneWidget);
    },
  );

  testWidgets('ikon hapus pada kolom pencarian mengosongkan kata kunci', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    final clearButton = find.byKey(const Key('dashboard-event-search-clear'));
    // Belum ada kata kunci: ikon hapus tidak ditampilkan.
    expect(clearButton, findsNothing);

    await tester.enterText(
      find.byKey(const Key('dashboard-event-search')),
      'Konser',
    );
    await tester.pumpAndSettle();
    expect(clearButton, findsOneWidget);

    await tester.tap(clearButton);
    await tester.pumpAndSettle();
    expect(clearButton, findsNothing);
    expect(find.text('FINIXIX'), findsOneWidget);
  });

  testWidgets('kartu event dan tombol Kelola tetap utuh saat mencari', (
    tester,
  ) async {
    await _pumpDashboard(tester, repository: repository);

    await tester.enterText(
      find.byKey(const Key('dashboard-event-search')),
      'Konser',
    );
    await tester.pumpAndSettle();

    // Kartu tidak berubah desain: masih ada tombol Kelola dan metrik jumlah.
    expect(find.byKey(const Key('dashboard-event-manage')), findsOneWidget);
    expect(find.text('Kelola'), findsOneWidget);
    expect(find.text('7 peserta'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const Key('dashboard-event-manage-pill')))
          .height,
      30,
    );
    expect(tester.takeException(), isNull);
  });
}
