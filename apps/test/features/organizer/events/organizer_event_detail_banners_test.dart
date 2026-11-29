/// Regresi penghapusan kotak informasi statis pada Detail Event.
///
/// Memastikan: (1) kotak penjelasan statis tidak lagi tampil di tab Ringkasan,
/// Informasi, dan Tiket; (2) peringatan penting, catatan validasi, serta seluruh
/// konten/formulir utama tetap tersedia.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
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

/// Repository palsu: hanya metode yang dipakai layar detail.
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
  }) async => <TicketTypeModel>[
    TicketTypeModel(
      id: 'tt-1',
      eventId: event.id,
      name: 'Reguler',
      price: 0,
      quota: 100,
      sold: 4,
    ),
  ];

  @override
  Future<OrganizerEventSummary> eventSummary({
    required String ownerId,
    required String eventId,
  }) async => const OrganizerEventSummary(
    eventId: 'evt-1',
    status: OrganizerEventStatus.published,
    ticketsSold: 4,
    participants: 4,
  );

  @override
  Future<List<OrganizerEventSalesPoint>> salesPoints({
    required String ownerId,
    required String eventId,
  }) async => const <OrganizerEventSalesPoint>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

EventModel _event({String status = OrganizerEventStatus.published}) =>
    EventModel(
      id: 'evt-1',
      organizerId: 'user-organizer-1',
      title: 'FINIXIX',
      category: 'Pameran',
      startDateTime: DateTime(2026, 12, 5, 19),
      endDateTime: DateTime(2026, 12, 5, 22),
      eventType: OrganizerEventFormat.offline,
      location: 'Padang',
      status: status,
    );

/// Menunggu beberapa frame tanpa `pumpAndSettle`.
///
/// Tab Ringkasan memuat `OrganizerStaffSection` yang menampilkan indikator
/// loading beranimasi terus saat service tidak tersedia di lingkungan uji,
/// sehingga `pumpAndSettle` tidak pernah selesai.
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  String status = OrganizerEventStatus.published,
}) async {
  // Lebar 480 dp: seluruh label tab (Ringkasan/Informasi/Tiket) berada dalam
  // area pandang sehingga dapat diketuk pada pengujian.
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
          eventId: 'evt-1',
          // Owner eksplisit: `restoreSession()` masih berjalan saat initState
          // sehingga `auth.user` belum terisi pada frame pertama.
          ownerId: 'user-organizer-1',
          repository: _FakeRepository(event: _event(status: status)),
        ),
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await _settle(tester);
}

/// Menggulir daftar pada tab aktif ke bawah agar widget di luar viewport dibuat.
Future<void> _scrollDown(WidgetTester tester, {int times = 3}) async {
  for (var i = 0; i < times; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await _settle(tester);
  }
}

void main() {
  testWidgets('tab Ringkasan tidak lagi menampilkan kotak info statis', (
    tester,
  ) async {
    await _pumpDetail(tester);

    expect(find.textContaining('Seluruh angka pada halaman ini'), findsNothing);
    expect(
      find.textContaining('Status tayang ditentukan oleh validasi'),
      findsNothing,
    );

    // Konten utama tetap ada: status, statistik, dan kartu seksi.
    expect(find.text('Dipublikasikan'), findsWidgets);
    expect(find.text('Tiket terjual'), findsOneWidget);
    expect(find.text('Jadwal'), findsOneWidget);
    expect(find.text('Lokasi dan format'), findsOneWidget);
  });

  testWidgets('tab Informasi tidak lagi menampilkan banner statis', (
    tester,
  ) async {
    await _pumpDetail(tester);
    await _openTab(tester, 'Informasi');

    expect(find.textContaining('Perubahan penting pada event'), findsNothing);
    expect(find.textContaining('Batas waktu pembayaran'), findsNothing);

    // Kartu informasi utama tetap tersedia.
    expect(find.text('Informasi dasar'), findsOneWidget);
    expect(find.text('Pengaturan registrasi'), findsOneWidget);

    // Tombol edit tetap ada (di bagian bawah daftar).
    await _scrollDown(tester);
    expect(find.byKey(const Key('info-edit-button')), findsOneWidget);
  });

  testWidgets('tab Tiket tidak lagi menampilkan kotak aturan tiket', (
    tester,
  ) async {
    await _pumpDetail(tester);
    await _openTab(tester, 'Tiket');

    expect(find.textContaining('Harga kategori tiket dikunci'), findsNothing);

    // Daftar kategori tiket, tombol tambah, dan aturan tiket tetap berfungsi.
    expect(find.textContaining('Kategori tiket'), findsOneWidget);
    expect(find.byKey(const Key('ticket-add-button')), findsOneWidget);
    expect(find.text('Reguler'), findsOneWidget);
  });

  testWidgets('peringatan penting saat event tidak dapat diubah tetap tampil', (
    tester,
  ) async {
    await _pumpDetail(tester, status: OrganizerEventStatus.pendingReview);
    await _openTab(tester, 'Informasi');
    await _scrollDown(tester);

    // Peringatan ini menjelaskan mengapa tombol edit tidak tersedia sehingga
    // wajib dipertahankan (bukan kotak informasi statis).
    expect(find.textContaining('tidak dapat diubah'), findsOneWidget);
    expect(find.byKey(const Key('info-edit-button')), findsNothing);
  });
}
