/// Regresi badge notifikasi pada header Organizer.
///
/// Menguji bahwa jumlah pada badge berasal dari data notifikasi sebenarnya
/// (bukan angka statis), tersembunyi saat tidak ada yang belum dibaca, memakai
/// format ringkas `99+`, menempel pada sudut kanan atas ikon, dan langsung
/// berubah ketika status baca diperbarui.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/shell/organizer_notification_bell.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/shell/organizer_shell.dart';
import 'package:e_ticket_event_qr_scane/providers/notification_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/notification/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Service palsu: jumlah notifikasi belum dibaca ditentukan oleh pengujian.
class _FakeNotificationService extends NotificationService {
  _FakeNotificationService(this.items);

  final List<Map<String, dynamic>> items;

  @override
  Future<List<Map<String, dynamic>>> listNotifications({
    Map<String, dynamic>? query,
  }) async => items.map((item) => Map<String, dynamic>.from(item)).toList();

  @override
  Future<void> markAsRead(String notificationId) async {
    for (final item in items) {
      if (item['id'] == notificationId) item['is_read'] = true;
    }
  }

  @override
  Future<void> markAllAsRead() async {
    for (final item in items) {
      item['is_read'] = true;
    }
  }
}

List<Map<String, dynamic>> _notifications({
  required int unread,
  int read = 1,
}) {
  return <Map<String, dynamic>>[
    for (var i = 0; i < unread; i++)
      <String, dynamic>{
        'id': 'unread-$i',
        'title': 'Notifikasi ${i + 1}',
        'message': 'Pesan ${i + 1}',
        'type': 'system',
        'is_read': false,
      },
    for (var i = 0; i < read; i++)
      <String, dynamic>{
        'id': 'read-$i',
        'title': 'Sudah dibaca ${i + 1}',
        'message': 'Pesan lama',
        'type': 'system',
        'is_read': true,
      },
  ];
}

Future<void> _pumpShell(
  WidgetTester tester,
  NotificationProvider provider,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ChangeNotifierProvider<NotificationProvider>.value(
      value: provider,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const OrganizerShell(
          currentRoute: AppRoutes.organizerDashboard,
          title: 'Dashboard',
          brandHeader: true,
          child: SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}


void main() {
  testWidgets('badge tersembunyi bila tidak ada notifikasi belum dibaca', (
    tester,
  ) async {
    final provider = NotificationProvider(
      notificationService: _FakeNotificationService(
        _notifications(unread: 0, read: 3),
      ),
    );
    await _pumpShell(tester, provider);

    expect(find.byKey(const Key('organizer-notification-badge')), findsNothing);
    // Ikon notifikasi tetap tersedia.
    expect(find.byTooltip('Notifikasi'), findsOneWidget);
  });

  for (final unread in <int>[1, 2]) {
    testWidgets('badge menampilkan angka sebenarnya ($unread)', (tester) async {
      final provider = NotificationProvider(
        notificationService: _FakeNotificationService(
          _notifications(unread: unread),
        ),
      );
      await _pumpShell(tester, provider);

      expect(
        find.byKey(const Key('organizer-notification-badge')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('organizer-notification-badge')),
          matching: find.text('$unread'),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('jumlah besar diringkas menjadi 99+', (tester) async {
    final provider = NotificationProvider(
      notificationService: _FakeNotificationService(
        _notifications(unread: 150, read: 0),
      ),
    );
    await _pumpShell(tester, provider);

    expect(find.text('99+'), findsOneWidget);
    expect(find.text('150'), findsNothing);
  });

  testWidgets('badge menempel pada sudut kanan atas ikon notifikasi', (
    tester,
  ) async {
    final provider = NotificationProvider(
      notificationService: _FakeNotificationService(_notifications(unread: 2)),
    );
    await _pumpShell(tester, provider);

    final iconRect = tester.getRect(find.byTooltip('Notifikasi'));
    final badgeRect = tester.getRect(
      find.byKey(const Key('organizer-notification-badge')),
    );

    // Badge berada di kuadran kanan-atas ikon, tidak menggantung di tepi kotak
    // area sentuh 44 dp.
    expect(badgeRect.center.dx, greaterThan(iconRect.center.dx));
    expect(badgeRect.center.dy, lessThan(iconRect.center.dy));
    expect(badgeRect.right, lessThanOrEqualTo(iconRect.right));
    expect(badgeRect.top, greaterThanOrEqualTo(iconRect.top));

    // Jarak ke sudut kanan atas glyph (22 dp di tengah kotak 44 dp) kecil.
    final glyphTopRight = Offset(
      iconRect.center.dx + 11,
      iconRect.center.dy - 11,
    );
    expect((badgeRect.center - glyphTopRight).distance, lessThan(6));
  });

  testWidgets('badge ikut berubah saat notifikasi ditandai dibaca', (
    tester,
  ) async {
    final provider = NotificationProvider(
      notificationService: _FakeNotificationService(_notifications(unread: 2)),
    );
    await _pumpShell(tester, provider);
    expect(find.text('2'), findsOneWidget);

    // Menandai satu notifikasi dibaca mengurangi badge secara langsung.
    await provider.markAsRead('unread-0');
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    // Semua dibaca: badge hilang sepenuhnya.
    await provider.markAllAsRead();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('organizer-notification-badge')), findsNothing);
  });

  test('read_at dari backend dihitung sebagai sudah dibaca', () async {
    // Bentuk respons API: tidak ada `is_read`, status baca ada pada `read_at`.
    final provider = NotificationProvider(
      notificationService: _FakeNotificationService(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'api-1',
          'title': 'Sudah dibaca',
          'body': 'Pesan',
          'category': 'system',
          'read_at': '2026-11-29T10:00:00.000Z',
        },
        <String, dynamic>{
          'id': 'api-2',
          'title': 'Belum dibaca',
          'body': 'Pesan',
          'category': 'system',
          'read_at': null,
        },
      ]),
    );
    await provider.loadNotifications();

    // Hanya baris tanpa `read_at` yang dihitung belum dibaca.
    expect(provider.unreadCount, 1);
  });

  test('label badge kosong untuk 0 dan ringkas di atas 99', () {
    expect(OrganizerNotificationBell.badgeLabel(0), '');
    expect(OrganizerNotificationBell.badgeLabel(1), '1');
    expect(OrganizerNotificationBell.badgeLabel(2), '2');
    expect(OrganizerNotificationBell.badgeLabel(99), '99');
    expect(OrganizerNotificationBell.badgeLabel(100), '99+');
  });
}

