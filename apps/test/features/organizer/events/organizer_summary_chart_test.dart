import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/events/widgets/organizer_summary_widgets.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/organizer_event_contract.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OrganizerMiniBarChart', () {
    testWidgets('menampilkan legend, total, dan detail interaktif saat batang diketuk', (
      tester,
    ) async {
      final series = <OrganizerEventSalesPoint>[
        OrganizerEventSalesPoint(
          date: DateTime(2026, 11, 29),
          tickets: 5,
          checkIns: 2,
        ),
        OrganizerEventSalesPoint(
          date: DateTime(2026, 11, 30),
          tickets: 12,
          checkIns: 8,
        ),
        OrganizerEventSalesPoint(
          date: DateTime(2026, 12, 1),
          tickets: 0,
          checkIns: 0,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: OrganizerMiniBarChart(series: series),
            ),
          ),
        ),
      );

      expect(find.text('Terjual (17)'), findsOneWidget);
      expect(find.text('Check-in (10)'), findsOneWidget);
      expect(find.text('30 Nov'), findsOneWidget);
      expect(find.text('1 Des'), findsOneWidget);
      expect(
        find.textContaining('Ketuk salah satu hari untuk melihat rincian'),
        findsOneWidget,
      );

      await tester.tap(find.text('30 Nov'));
      await tester.pumpAndSettle();

      expect(
        find.text('30 Nov 2026: 12 terjual · 8 check-in'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('menampilkan keterangan jelas saat seluruh nilai nol', (
      tester,
    ) async {
      final series = <OrganizerEventSalesPoint>[
        OrganizerEventSalesPoint(
          date: DateTime(2026, 12, 1),
          tickets: 0,
          checkIns: 0,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: OrganizerMiniBarChart(series: series),
          ),
        ),
      );

      expect(find.text('Terjual (0)'), findsOneWidget);
      expect(find.text('Check-in (0)'), findsOneWidget);
      expect(
        find.textContaining('Belum ada transaksi pada periode ini'),
        findsOneWidget,
      );
    });
  });
}
