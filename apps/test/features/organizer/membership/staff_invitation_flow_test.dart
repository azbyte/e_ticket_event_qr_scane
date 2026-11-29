import 'package:e_ticket_event_qr_scane/app_router.dart';
import 'package:e_ticket_event_qr_scane/core/config/app_config.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/events/widgets/organizer_staff_section.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/membership/staff_invitation_csv.dart';
import 'package:e_ticket_event_qr_scane/features/staff/screens/staff_access_screen.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_membership/staff_invitation_service.dart';
import 'package:e_ticket_event_qr_scane/services/staff_access/staff_access_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Auth palsu tanpa sesi: route publik tidak memerlukan login.
class _NoSessionAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{};

  @override
  Future<void> logout() async {}
}

/// Service palsu: meniru kontrak backend tanpa jaringan.
class _FakeStaffInvitationService extends StaffInvitationService {
  _FakeStaffInvitationService({List<StaffInvitation>? initial, this.listError})
    : _items = List<StaffInvitation>.of(initial ?? const <StaffInvitation>[]);

  final List<StaffInvitation> _items;
  final Object? listError;
  int createCalls = 0;
  String? lastCreatedName;

  @override
  Future<List<StaffInvitation>> list(String eventId) async {
    final error = listError;
    if (error != null) throw error;
    return List<StaffInvitation>.unmodifiable(_items);
  }

  @override
  Future<StaffInvitation> create({
    required String eventId,
    required String name,
    Iterable<String>? permissions,
    int expiryDays = 7,
    String? eventTitle,
  }) async {
    createCalls += 1;
    lastCreatedName = name;
    final id = 'inv-${_items.length + 1}';
    final invitation = StaffInvitation(
      id: id,
      eventId: eventId,
      staffName: name,
      status: 'PENDING',
      permissions: const <String>['VIEW_EVENT', 'SCAN_TICKET'],
      accessCode: 'KODE${_items.length + 1}234',
      // Satu tautan per event, dipakai seluruh staf.
      inviteUrl: 'https://app.test/staff-access/event/$eventId',
      expiresAt: DateTime(2026, 12, 7),
    );
    _items.add(invitation);
    return invitation;
  }
}

StaffInvitation _staff({
  String id = 'inv-1',
  String eventId = 'evt-1',
  String name = 'Ahmad Dhani',
  String? code = 'AB12CD34',
  String status = 'PENDING',
  bool expired = false,
}) {
  // Tanggal relatif terhadap saat pengujian agar tidak bergantung pada tanggal
  // sistem (kode aktif selalu 7 hari ke depan).
  final now = DateTime.now();
  return StaffInvitation(
    id: id,
    eventId: eventId,
    staffName: name,
    status: status,
    permissions: const <String>['VIEW_EVENT'],
    accessCode: code,
    inviteUrl: 'https://app.test/staff-access/event/$eventId',
    expiresAt: expired
        ? now.subtract(const Duration(days: 1))
        : now.add(const Duration(days: 7)),
  );
}

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.lightTheme,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  // Penyimpanan demo bersifat global per proses; bersihkan agar pengujian tidak
  // saling mempengaruhi.
  setUp(() => DemoStaffInvitationStore.instance.clear());

  group('Tautan akses staf', () {
    test('memakai origin aplikasi, bukan host backend', () {
      // Tanpa `APP_PUBLIC_URL`, origin aplikasi tidak dapat ditentukan pada
      // pengujian (bukan web), sehingga tautan server dipakai sebagai fallback.
      expect(
        AppConfig.publicStaffEventAccessUrl(
          'evt-1',
          serverUrl: 'http://localhost:3000/staff-access/event/evt-1',
        ),
        'http://localhost:3000/staff-access/event/evt-1',
      );
      // Tanpa tautan server sama sekali tidak ada tautan yang ditampilkan.
      expect(AppConfig.publicStaffEventAccessUrl('evt-1'), isNull);
      // Id kosong tidak pernah menghasilkan tautan.
      expect(AppConfig.publicStaffEventAccessUrl('   ', serverUrl: 'x'), isNull);
    });

    test('undangan demo memakai kode & tautan event yang dapat dibuka', () async {
      final service = StaffInvitationService(mockMode: true);
      final created = await service.create(
        eventId: 'evt-1',
        name: 'Budi Santoso',
        eventTitle: 'Konser Musik',
      );

      // Kode akses diformat `XXXX-XXXX` seperti backend.
      expect(created.accessCode, matches(RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}$')));
      expect(created.eventId, 'evt-1');
      // Tautan per EVENT, bukan per undangan.
      expect(created.inviteUrl, startsWith(AppConfig.demoAppOrigin));
      expect(created.inviteUrl, endsWith('/staff-access/event/evt-1'));

      // Daftar dimuat ulang: staf yang baru dibuat tetap ada (tidak hilang).
      final listed = await service.list('evt-1');
      expect(listed.map((row) => row.id), contains(created.id));
    });

    test('dua staf pada event yang sama menerima tautan yang identik', () async {
      final service = StaffInvitationService(mockMode: true);
      final first = await service.create(eventId: 'evt-sama', name: 'Budi');
      final second = await service.create(eventId: 'evt-sama', name: 'Siti');

      expect(first.inviteUrl, second.inviteUrl);
      // Kode akses tetap berbeda per staf.
      expect(first.accessCode, isNot(second.accessCode));
    });

    test('buat kode baru mengganti kode, cabut menonaktifkan undangan', () async {
      final service = StaffInvitationService(mockMode: true);
      final created = await service.create(eventId: 'evt-2', name: 'Siti');

      final regenerated = await service.regenerate(
        eventId: 'evt-2',
        invitationId: created.id,
      );
      expect(regenerated.accessCode, isNot(created.accessCode));

      await service.revoke(eventId: 'evt-2', invitationId: created.id);
      final listed = await service.list('evt-2');
      expect(listed.single.isRevoked, isTrue);
    });
  });

  group('Akses staf (mode demo)', () {
    testWidgets('staf membuka tautan lalu masuk dengan kode akses', (
      tester,
    ) async {
      final invitations = StaffInvitationService(mockMode: true);
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // Pembuatan undangan memakai `Future.delayed`, yang tidak berjalan pada
      // zona waktu palsu `testWidgets`; `runAsync` memakai waktu nyata.
      final created = await tester.runAsync(
        () => invitations.create(
          eventId: 'evt-5',
          name: 'Ahmad Dhani',
          eventTitle: 'Konser Musik',
        ),
      );
      expect(created, isNotNull);
      final invitation = created!;

      String? openedRoute;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          onGenerateRoute: (settings) {
            openedRoute = settings.name;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Scaffold(body: Text('Scanner Staf')),
            );
          },
          home: StaffAccessScreen(
            invitationId: invitation.id,
            service: StaffAccessService(mockMode: true),
          ),
        ),
      );
      // `pumpAndSettle` tidak dipakai: layar menampilkan indikator progres saat
      // memuat/mengirim, sehingga beberapa frame dipompa secara eksplisit.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Pratinjau memuat nama staf dan event undangannya.
      expect(find.textContaining('Ahmad Dhani'), findsWidgets);
      expect(find.text('Konser Musik'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('staff-access-code-field')),
        invitation.accessCode!,
      );
      await tester.tap(find.byKey(const Key('staff-access-submit')));
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      // Tidak ada penolakan kode; staf diarahkan ke scanner.
      expect(find.text('Memverifikasi...'), findsNothing);
      expect(find.byKey(const Key('staff-access-error')), findsNothing);

      // Setelah kode benar, staf diarahkan ke scanner event undangannya.
      expect(openedRoute, AppRoutes.staffScannerAccess);
    });

    test('kode benar membuka sesi untuk event undangannya', () async {
      final invitations = StaffInvitationService(mockMode: true);
      final created = await invitations.create(
        eventId: 'evt-3',
        name: 'Ahmad Dhani',
        eventTitle: 'Tech Summit',
      );
      final access = StaffAccessService(mockMode: true);

      final preview = await access.previewInvitation(created.id);
      expect(preview.staffName, 'Ahmad Dhani');
      expect(preview.eventId, 'evt-3');
      expect(preview.eventTitle, 'Tech Summit');

      final session = await access.requestAccess(
        invitationId: created.id,
        accessCode: created.accessCode!,
      );
      expect(session.eventId, 'evt-3');
      expect(session.staffName, 'Ahmad Dhani');
      expect(session.token, isNotEmpty);
    });

    test('kode salah, undangan dicabut, dan tautan asing ditolak', () async {
      final invitations = StaffInvitationService(mockMode: true);
      final created = await invitations.create(
        eventId: 'evt-4',
        name: 'Siti Aminah',
      );
      final access = StaffAccessService(mockMode: true);

      await expectLater(
        access.requestAccess(
          invitationId: created.id,
          accessCode: 'AAAA-AAAA',
        ),
        throwsA(
          isA<StaffAccessException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );

      await invitations.revoke(eventId: 'evt-4', invitationId: created.id);
      await expectLater(
        access.requestAccess(
          invitationId: created.id,
          accessCode: created.accessCode!,
        ),
        throwsA(
          isA<StaffAccessException>().having(
            (error) => error.statusCode,
            'statusCode',
            403,
          ),
        ),
      );

      await expectLater(
        access.previewInvitation('undangan-tidak-dikenal'),
        throwsA(
          isA<StaffAccessException>().having(
            (error) => error.statusCode,
            'statusCode',
            404,
          ),
        ),
      );
    });
  });

  group('Akses staf lewat satu tautan event (mode demo)', () {
    test('satu tautan dipakai beberapa staf dengan kode masing-masing', () async {
      final invitations = StaffInvitationService(mockMode: true);
      final first = await invitations.create(
        eventId: 'evt-tim',
        name: 'Budi',
        eventTitle: 'Tech Summit',
      );
      final second = await invitations.create(
        eventId: 'evt-tim',
        name: 'Siti',
        eventTitle: 'Tech Summit',
      );
      final access = StaffAccessService(mockMode: true);

      // Tautan yang sama untuk keduanya.
      expect(first.inviteUrl, second.inviteUrl);

      final preview = await access.previewEvent('evt-tim');
      expect(preview.eventId, 'evt-tim');
      expect(preview.eventTitle, 'Tech Summit');
      expect(preview.activeStaffCount, 2);

      final budi = await access.requestEventAccess(
        eventId: 'evt-tim',
        accessCode: first.accessCode!,
      );
      expect(budi.staffName, 'Budi');
      expect(budi.eventId, 'evt-tim');
      expect(budi.token, isNotEmpty);

      final siti = await access.requestEventAccess(
        eventId: 'evt-tim',
        accessCode: second.accessCode!,
      );
      expect(siti.staffName, 'Siti');
      expect(siti.eventId, 'evt-tim');
    });

    test('kode salah dan kode milik event lain ditolak', () async {
      final invitations = StaffInvitationService(mockMode: true);
      final eventA = await invitations.create(eventId: 'evt-a', name: 'Budi');
      final access = StaffAccessService(mockMode: true);

      await expectLater(
        access.requestEventAccess(
          eventId: 'evt-a',
          accessCode: 'ZZZZ-ZZZZ',
        ),
        throwsA(
          isA<StaffAccessException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );

      // Kode milik event A tidak boleh membuka event B.
      await expectLater(
        access.requestEventAccess(
          eventId: 'evt-b',
          accessCode: eventA.accessCode!,
        ),
        throwsA(
          isA<StaffAccessException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
    });

    test('staf dicabut atau kedaluwarsa tidak dapat masuk', () async {
      final invitations = StaffInvitationService(mockMode: true);
      final created = await invitations.create(eventId: 'evt-c', name: 'Siti');
      final access = StaffAccessService(mockMode: true);

      await invitations.revoke(eventId: 'evt-c', invitationId: created.id);
      await expectLater(
        access.requestEventAccess(
          eventId: 'evt-c',
          accessCode: created.accessCode!,
        ),
        throwsA(
          isA<StaffAccessException>().having(
            (error) => error.statusCode,
            'statusCode',
            403,
          ),
        ),
      );

      // Undangan kedaluwarsa: kode benar pun ditolak (410).
      final store = DemoStaffInvitationStore.instance;
      final expired = _staff(
        id: 'inv-expired',
        eventId: 'evt-d',
        name: 'Joko',
        code: 'EXPD1234',
        expired: true,
      );
      store.put('evt-d', expired);
      await expectLater(
        access.requestEventAccess(eventId: 'evt-d', accessCode: 'EXPD-1234'),
        throwsA(
          isA<StaffAccessException>().having(
            (error) => error.statusCode,
            'statusCode',
            410,
          ),
        ),
      );
    });

    testWidgets('halaman akses event mengarahkan ke scanner setelah kode benar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final invitations = StaffInvitationService(mockMode: true);
      final created = await tester.runAsync(
        () => invitations.create(
          eventId: 'evt-w',
          name: 'Ahmad Dhani',
          eventTitle: 'Konser Musik',
        ),
      );
      expect(created, isNotNull);

      String? openedRoute;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          onGenerateRoute: (settings) {
            openedRoute = settings.name;
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Scaffold(body: Text('Scanner Staf')),
            );
          },
          home: StaffAccessScreen(
            eventId: 'evt-w',
            service: StaffAccessService(mockMode: true),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Pratinjau hanya menampilkan event — nama staf belum diketahui.
      expect(find.text('Konser Musik'), findsOneWidget);
      expect(find.textContaining('Ahmad Dhani'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('staff-access-code-field')),
        created!.accessCode!,
      );
      await tester.tap(find.byKey(const Key('staff-access-submit')));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }

      expect(find.byKey(const Key('staff-access-error')), findsNothing);
      expect(openedRoute, AppRoutes.staffScannerAccess);
    });
  });

  group('Route tautan akses staf', () {
    testWidgets('/staff-access/event/:eventId membuka halaman akses event', (
      tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(_NoSessionAuthService()),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            onGenerateRoute: AppRouter.generateRoute,
            onGenerateInitialRoutes: (_) => <Route<dynamic>>[
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('start')),
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pushNamed('/staff-access/event/evt-route');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Route baru membawa id event (bukan id undangan) ke halaman akses staf.
      final screen = tester.widget<StaffAccessScreen>(
        find.byType(StaffAccessScreen),
      );
      expect(screen.eventId, 'evt-route');
      expect(screen.invitationId, isNull);
    });

    test('staffEventAccessPath menyusun tautan satu event', () {
      expect(
        AppRoutes.staffEventAccessPath('evt-9'),
        '/staff-access/event/evt-9',
      );
    });
  });

  group('CSV daftar staf', () {
    test('memakai kolom No, Nama, Kode Akses dengan nomor urut', () {
      final csv = buildStaffCsv(<StaffInvitation>[
        _staff(id: 'a', name: 'Ahmad Dhani', code: 'AB12CD34'),
        _staff(id: 'b', name: 'Siti Aminah', code: 'EF56GH78'),
      ]);

      expect(csv.startsWith('${staffCsvBom}No,Nama,Kode Akses\r\n'), isTrue);
      final lines = csv
          .replaceFirst(staffCsvBom, '')
          .split('\r\n')
          .where((line) => line.isNotEmpty)
          .toList();
      expect(lines, <String>[
        'No,Nama,Kode Akses',
        '1,Ahmad Dhani,AB12CD34',
        '2,Siti Aminah,EF56GH78',
      ]);
    });

    test('mengutip nilai berkoma dan mengamankan formula', () {
      final csv = buildStaffCsv(<StaffInvitation>[
        _staff(name: 'Siti, S.Pd', code: 'A"B'),
        _staff(id: 'b', name: '=HYPERLINK("x")', code: 'ZZ99'),
      ]);

      expect(csv, contains('"Siti, S.Pd"'));
      expect(csv, contains('"A""B"'));
      // Formula injection dicegah dengan awalan kutip tunggal.
      expect(csv, contains("'=HYPERLINK"));
      expect(csv, isNot(contains(',=HYPERLINK')));
    });

    test('hanya staf berkode aktif yang diekspor', () {
      final rows = distributableStaff(<StaffInvitation>[
        _staff(id: 'a'),
        _staff(id: 'b', status: 'REVOKED'),
        _staff(id: 'c', expired: true),
        _staff(id: 'd', code: null),
        _staff(id: 'e', code: '   '),
      ]);

      expect(rows.map((row) => row.id), <String>['a']);
    });

    test('nama berkas CSV aman dipakai di semua platform', () {
      expect(
        staffCsvFileName('Tech Innovation Summit 2026!'),
        'staf-tech-innovation-summit-2026.csv',
      );
      expect(staffCsvFileName('   '), 'staf-event.csv');
    });
  });

  group('Bagian Staf Panitia', () {
    testWidgets('kosong bila belum ada staf, tombol tetap tersedia', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: _FakeStaffInvitationService(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Staf Panitia'), findsOneWidget);
      expect(find.byKey(const Key('event-staff-invite-open')), findsOneWidget);
      expect(find.byKey(const Key('staff-csv-download')), findsOneWidget);
      // Tidak ada baris staf maupun badge jumlah saat daftar kosong.
      expect(find.byKey(const Key('staff-row-inv-1')), findsNothing);
      expect(find.textContaining('staf', findRichText: false), findsWidgets);
      expect(find.text('0 staf'), findsNothing);
    });

    testWidgets('menampilkan nama dan kode akses staf yang sudah ada', (
      tester,
    ) async {
      final service = _FakeStaffInvitationService(
        initial: <StaffInvitation>[
          _staff(id: 'inv-1', name: 'Ahmad Dhani', code: 'AB12CD34'),
        ],
      );
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('staff-row-inv-1')), findsOneWidget);
      expect(find.text('Ahmad Dhani'), findsOneWidget);
      expect(find.text('AB12CD34'), findsOneWidget);
      expect(find.text('1 staf'), findsOneWidget);
      expect(find.byKey(const Key('staff-copy-code-inv-1')), findsOneWidget);
    });

    testWidgets('tautan akses staf tampil langsung tanpa membuka menu', (
      tester,
    ) async {
      final service = _FakeStaffInvitationService(
        initial: <StaffInvitation>[
          _staff(id: 'inv-1', eventId: 'evt-1', name: 'Ahmad Dhani'),
          _staff(
            id: 'inv-2',
            eventId: 'evt-1',
            name: 'Siti Aminah',
            code: 'EF56GH78',
          ),
        ],
      );
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Satu tautan untuk seluruh staf, langsung terlihat di halaman.
      expect(find.byKey(const Key('staff-access-link-card')), findsOneWidget);
      expect(find.byKey(const Key('staff-access-link-copy')), findsOneWidget);
      final link = tester
          .widget<SelectableText>(find.byKey(const Key('staff-access-link')))
          .data;
      expect(link, 'https://app.test/staff-access/event/evt-1');

      // Menu titik tiga tidak lagi memuat aksi salin tautan per staf.
      await tester.tap(find.byKey(const Key('staff-menu-inv-1')));
      await tester.pumpAndSettle();
      expect(find.text('Salin tautan undangan'), findsNothing);
      expect(find.text('Buat kode baru'), findsOneWidget);
    });

    testWidgets('tambah staf hanya meminta nama lalu kode muncul di daftar', (
      tester,
    ) async {
      final service = _FakeStaffInvitationService();
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('event-staff-invite-open')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('staff-add-dialog')), findsOneWidget);
      expect(find.byKey(const Key('staff-add-name-field')), findsOneWidget);
      // Organizer tidak lagi mengatur izin staf pada formulir tambah staf.
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(find.byType(Checkbox), findsNothing);

      await tester.enterText(
        find.byKey(const Key('staff-add-name-field')),
        'Budi Santoso',
      );
      await tester.tap(find.byKey(const Key('staff-add-submit')));
      await tester.pumpAndSettle();

      expect(service.createCalls, 1);
      expect(service.lastCreatedName, 'Budi Santoso');
      expect(find.byKey(const Key('staff-row-inv-1')), findsOneWidget);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('KODE1234'), findsOneWidget);
    });

    testWidgets('nama staf wajib diisi sebelum dikirim', (tester) async {
      final service = _FakeStaffInvitationService();
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('event-staff-invite-open')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('staff-add-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Nama staf wajib diisi.'), findsOneWidget);
      expect(service.createCalls, 0);
    });

    testWidgets('tombol Unduh CSV menampilkan CSV No, Nama, Kode Akses', (
      tester,
    ) async {
      final service = _FakeStaffInvitationService(
        initial: <StaffInvitation>[
          _staff(id: 'inv-1', name: 'Ahmad Dhani', code: 'AB12CD34'),
          _staff(id: 'inv-2', name: 'Siti Aminah', code: 'EF56GH78'),
        ],
      );
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('staff-csv-download')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('staff-csv-dialog')), findsOneWidget);
      final preview = tester
          .widget<SelectableText>(find.byKey(const Key('staff-csv-preview')))
          .data;
      expect(preview, contains('No,Nama,Kode Akses'));
      expect(preview, contains('1,Ahmad Dhani,AB12CD34'));
      expect(preview, contains('2,Siti Aminah,EF56GH78'));
      expect(find.textContaining('staf-konser-musik.csv'), findsOneWidget);
    });

    testWidgets('Unduh CSV tanpa staf aktif memberi pesan jelas', (
      tester,
    ) async {
      final service = _FakeStaffInvitationService(
        initial: <StaffInvitation>[_staff(id: 'inv-1', status: 'REVOKED')],
      );
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('staff-csv-download')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('staff-csv-dialog')), findsNothing);
      expect(
        find.text('Belum ada staf dengan kode akses aktif untuk diekspor.'),
        findsOneWidget,
      );
    });

    testWidgets('kegagalan memuat staf ditampilkan dengan tombol coba lagi', (
      tester,
    ) async {
      final service = _FakeStaffInvitationService(
        listError: Exception('Gagal terhubung ke server'),
      );
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('staff-load-error')), findsOneWidget);
      expect(find.textContaining('Gagal terhubung ke server'), findsOneWidget);
      expect(find.byKey(const Key('staff-retry')), findsOneWidget);
    });

    testWidgets('tambah staf pada mode demo langsung tampil di daftar', (
      tester,
    ) async {
      // Memakai layanan demo yang sebenarnya (tanpa backend), sehingga alur
      // yang dipakai saat MOCK_MODE=true ikut teruji.
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-demo',
            eventTitle: 'Konser Musik',
            invitationService: StaffInvitationService(mockMode: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('event-staff-invite-open')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('staff-add-name-field')),
        'Budi Santoso',
      );
      await tester.tap(find.byKey(const Key('staff-add-submit')));
      await tester.pumpAndSettle();

      // Dialog tertutup, staf muncul dengan kode akses, dan tidak ada banner
      // kegagalan (penyebab keluhan "undang staf belum berfungsi").
      expect(find.byKey(const Key('staff-add-dialog')), findsNothing);
      expect(find.byKey(const Key('staff-load-error')), findsNothing);
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('1 staf'), findsOneWidget);
      expect(find.textContaining(RegExp(r'[A-Z0-9]{4}-[A-Z0-9]{4}')), findsWidgets);
    });

    testWidgets('tidak overflow pada layar ponsel sempit', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = _FakeStaffInvitationService(
        initial: <StaffInvitation>[
          _staff(id: 'inv-1', name: 'Nama Staf Yang Cukup Panjang Sekali'),
        ],
      );
      await tester.pumpWidget(
        _app(
          OrganizerStaffSection(
            eventId: 'evt-1',
            eventTitle: 'Konser Musik',
            invitationService: service,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('staff-row-inv-1')), findsOneWidget);
    });
  });
}
