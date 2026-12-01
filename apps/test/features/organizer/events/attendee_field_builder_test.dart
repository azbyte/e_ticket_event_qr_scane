import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/events/widgets/attendee_field_builder.dart';
import 'package:e_ticket_event_qr_scane/models/event/attendee_field_definition.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('optional required switch is enabled and visibly changes state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: AttendeeFieldDialog(
            existing: AttendeeFieldDefinition(key: 'nim', label: 'NIM'),
            takenKeys: <String>{},
          ),
        ),
      ),
    );

    var tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isFalse);
    expect(tile.onChanged, isNotNull);
    expect(
      tile.thumbColor!.resolve(<WidgetState>{WidgetState.selected}),
      AppTheme.primaryColor,
    );
    expect(
      tile.thumbColor!.resolve(<WidgetState>{WidgetState.disabled}),
      AppTheme.ashGray,
    );

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isTrue);
  });

  testWidgets('locked required fields stay disabled with a muted style', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: AttendeeFieldDialog(
            existing: AttendeeFieldDefinition(
              key: 'name',
              label: 'Nama Lengkap',
              required: true,
            ),
            takenKeys: <String>{},
          ),
        ),
      ),
    );

    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isTrue);
    expect(tile.onChanged, isNull);
    expect(
      tile.thumbColor!.resolve(<WidgetState>{WidgetState.disabled}),
      AppTheme.ashGray,
    );
  });
}
