import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/event_moderation_screen.dart';
import 'package:e_ticket_event_qr_scane/features/admin/shell/admin_widgets.dart';
import 'package:e_ticket_event_qr_scane/features/admin/tabs/admin_tab_controller.dart';
import 'package:e_ticket_event_qr_scane/models/event/event_model.dart';
import 'package:e_ticket_event_qr_scane/models/report/support_report_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/providers/report_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_contract.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'usr-admin-01',
    'name': 'Sari Admin',
    'email': 'sari@example.com',
    'username': 'sari',
    'role': 'admin',
  };

  @override
  Future<void> logout() async {}
}

class _StubReportProvider extends ReportProvider {
  @override
  Future<bool> loadReports({Map<String, dynamic>? query}) async => true;

  @override
  List<SupportReportModel> get reports => const <SupportReportModel>[];
}

class _FakeModerationRepository implements OrganizerEventRepository {
  _FakeModerationRepository(List<EventModel> initialEvents)
    : _events = List<EventModel>.from(initialEvents);

  final List<EventModel> _events;
  final List<({String eventId, String status, String? note})> moderationCalls =
      <({String eventId, String status, String? note})>[];

  @override
  Future<List<EventModel>> listPlatformEvents({
    OrganizerEventFilter filter = OrganizerEventFilter.all,
    String search = '',
  }) async => List<EventModel>.unmodifiable(_events);

  @override
  Future<EventModel> simulatePlatformModeration({
    required String eventId,
    required String status,
    String? note,
  }) async {
    moderationCalls.add((eventId: eventId, status: status, note: note));
    final index = _events.indexWhere((event) => event.id == eventId);
    final current = _events[index];
    final updated = current.copyWith(status: status, reviewNote: note);
    _events[index] = updated;
    return updated;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<EventModel> _sampleEvents() {
  final start = DateTime(2026, 12, 10, 9, 0);
  final end = DateTime(2026, 12, 10, 17, 0);
  return <EventModel>[
    EventModel(
      id: 'evt-pending',
      organizerId: 'org-1',
      organizerName: 'Komunitas Musik Nusantara',
      title: 'Konser Senja Review',
      description: 'Pertunjukan akustik senja.',
      category: 'Musik',
      startDateTime: start,
      endDateTime: end,
      location: 'Bandung',
      eventType: 'offline',
      contactInfo: 'musik@example.com',
      status: OrganizerEventStatus.pendingReview,
    ),
    EventModel(
      id: 'evt-published',
      organizerId: 'org-2',
      organizerName: 'Tech Hub Jakarta',
      title: 'Konferensi Flutter Indonesia',
      description: 'Konferensi pengembang aplikasi.',
      category: 'Seminar',
      startDateTime: start,
      endDateTime: end,
      location: 'Jakarta Selatan',
      eventType: 'hybrid',
      contactInfo: 'tech@example.com',
      status: OrganizerEventStatus.published,
    ),
    EventModel(
      id: 'evt-approved',
      organizerId: 'org-3',
      organizerName: 'Studio Desain Kreatif',
      title: 'Workshop UI Nusantara',
      description: 'Belajar desain antarmuka.',
      category: 'Workshop',
      startDateTime: start,
      endDateTime: end,
      location: 'Yogyakarta',
      eventType: 'online',
      contactInfo: 'ui@example.com',
      status: OrganizerEventStatus.approved,
    ),
    EventModel(
      id: 'evt-suspended',
      organizerId: 'org-4',
      organizerName: 'Panitia Lari Kota',
      title: 'Maraton Malam Ditangguhkan',
      description: 'Lari malam kota.',
      category: 'Olahraga',
      startDateTime: start,
      endDateTime: end,
      location: 'Surabaya',
      eventType: 'offline',
      contactInfo: 'lari@example.com',
      status: OrganizerEventStatus.suspended,
      reviewNote: 'Menunggu verifikasi izin keramaian.',
    ),
    EventModel(
      id: 'evt-revision',
      organizerId: 'org-5',
      organizerName: 'Pameran Karya',
      title: 'Ekspo Seni Perlu Revisi',
      category: 'Pameran',
      startDateTime: start,
      endDateTime: end,
      location: 'Semarang',
      eventType: 'offline',
      status: OrganizerEventStatus.revisionRequested,
    ),
    EventModel(
      id: 'evt-rejected',
      organizerId: 'org-6',
      organizerName: 'Komunitas Uji',
      title: 'Bazar Ditolak',
      category: 'Komunitas',
      startDateTime: start,
      endDateTime: end,
      location: 'Medan',
      eventType: 'offline',
      status: OrganizerEventStatus.rejected,
    ),
  ];
}

Widget _wrapWithAuth(Widget child) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
      ),
      // Shell Admin memuat tab Profil yang memakai state tema.
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  testWidgets(
    'halaman Moderasi hanya menampilkan tiga filter status dan rapi di berbagai ukuran layar',
    (tester) async {
      for (final size in const <Size>[
        Size(320, 640),
        Size(390, 844),
        Size(1280, 900),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repository = _FakeModerationRepository(_sampleEvents());
        await tester.pumpWidget(
          _wrapWithAuth(EventModerationScreen(repository: repository)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AdminFilterChip), findsNWidgets(3));
        expect(find.text('Menunggu Review'), findsOneWidget);
        expect(find.text('Ditangguhkan'), findsOneWidget);
        expect(find.text('Disetujui/Tayang'), findsOneWidget);

        final pendingLeft = tester.getTopLeft(find.text('Menunggu Review')).dx;
        final suspendedLeft = tester.getTopLeft(find.text('Ditangguhkan')).dx;
        final publishedLeft =
            tester.getTopLeft(find.text('Disetujui/Tayang')).dx;
        expect(pendingLeft, lessThan(suspendedLeft));
        expect(suspendedLeft, lessThan(publishedLeft));

        expect(find.text('Butuh Revisi'), findsNothing);
        expect(find.text('Ditolak'), findsNothing);
        expect(find.text('Semua Event'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'setiap filter hanya menampilkan event sesuai status dan pencarian tetap berjalan',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = _FakeModerationRepository(_sampleEvents());
      await tester.pumpWidget(
        _wrapWithAuth(EventModerationScreen(repository: repository)),
      );
      await tester.pumpAndSettle();

      // Default: Menunggu Review
      expect(find.text('Konser Senja Review'), findsOneWidget);
      expect(find.text('Konferensi Flutter Indonesia'), findsNothing);
      expect(find.text('Workshop UI Nusantara'), findsNothing);
      expect(find.text('Maraton Malam Ditangguhkan'), findsNothing);
      expect(find.text('Ekspo Seni Perlu Revisi'), findsNothing);
      expect(find.text('Bazar Ditolak'), findsNothing);

      // Pindah ke filter Disetujui/Tayang (mencakup published dan approved)
      await tester.tap(find.text('Disetujui/Tayang'));
      await tester.pumpAndSettle();

      expect(find.text('Konferensi Flutter Indonesia'), findsOneWidget);
      expect(find.text('Workshop UI Nusantara'), findsOneWidget);
      expect(find.text('Konser Senja Review'), findsNothing);
      expect(find.text('Maraton Malam Ditangguhkan'), findsNothing);
      expect(find.text('Ekspo Seni Perlu Revisi'), findsNothing);
      expect(find.text('Bazar Ditolak'), findsNothing);

      // Uji pencarian pada filter Disetujui/Tayang
      await tester.enterText(find.byType(TextField), 'yogyakarta');
      await tester.pumpAndSettle();

      expect(find.text('Workshop UI Nusantara'), findsOneWidget);
      expect(find.text('Konferensi Flutter Indonesia'), findsNothing);

      // Hapus pencarian
      await tester.tap(find.byTooltip('Hapus pencarian'));
      await tester.pumpAndSettle();

      expect(find.text('Workshop UI Nusantara'), findsOneWidget);
      expect(find.text('Konferensi Flutter Indonesia'), findsOneWidget);

      // Pindah ke filter Ditangguhkan
      await tester.tap(find.text('Ditangguhkan'));
      await tester.pumpAndSettle();

      expect(find.text('Maraton Malam Ditangguhkan'), findsOneWidget);
      expect(find.text('Konferensi Flutter Indonesia'), findsNothing);
      expect(find.text('Ekspo Seni Perlu Revisi'), findsNothing);
      expect(find.text('Bazar Ditolak'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'navigasi tab Moderasi, detail event, dan penangguhan event berjalan baik',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = _FakeModerationRepository(_sampleEvents());
      await tester.pumpWidget(
        _wrapWithAuth(
          AdminTabController(
            eventRepository: repository,
            reportProvider: _StubReportProvider(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Navigasi ke tab Moderasi
      await tester.tap(find.text('Moderasi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Moderasi & Event Platform'), findsOneWidget);
      expect(find.byType(AdminFilterChip), findsNWidgets(3));
      expect(find.text('Konser Senja Review'), findsOneWidget);

      // Pilih Disetujui/Tayang lalu buka Detail event
      await tester.tap(find.text('Disetujui/Tayang'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Detail').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Deskripsi Acara:'), findsOneWidget);
      expect(find.text('Jadwal & Lokasi:'), findsOneWidget);
      await tester.tap(find.text('Tutup Detail'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Tangguhkan event pertama pada Disetujui/Tayang
      await tester.tap(find.text('Tangguhkan').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Tangguhkan Event?'), findsOneWidget);
      final dialogField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(dialogField, 'Pelanggaran syarat penyelenggaraan.');
      await tester.tap(find.text('Tangguhkan Event'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(repository.moderationCalls, hasLength(1));
      expect(repository.moderationCalls.single.eventId, 'evt-published');
      expect(
        repository.moderationCalls.single.status,
        OrganizerEventStatus.suspended,
      );
      expect(
        repository.moderationCalls.single.note,
        'Pelanggaran syarat penyelenggaraan.',
      );

      // Event berpindah dari Disetujui/Tayang ke Ditangguhkan
      expect(find.text('Konferensi Flutter Indonesia'), findsNothing);
      await tester.tap(find.text('Ditangguhkan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Konferensi Flutter Indonesia'), findsOneWidget);
      expect(
        find.text('Alasan: "Pelanggaran syarat penyelenggaraan."'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
