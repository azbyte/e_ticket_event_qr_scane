import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/screens/event_form_screen.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_events/mock_organizer_event_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Future<void> _pumpEventForm(
  WidgetTester tester, {
  required Size size,
  required MockOrganizerEventRepository repository,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>(
      create: (_) => AuthProvider(AuthService()),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: EventFormScreen(repository: repository, ownerId: 'owner-test'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

MockOrganizerEventRepository _emptyRepository() =>
    MockOrganizerEventRepository(events: const [], latency: Duration.zero);

Finder _inputDecoration(String label) => find.byWidgetPredicate(
  (widget) => widget is InputDecorator && widget.decoration.labelText == label,
);

double _gapBetween(WidgetTester tester, Finder above, Finder below) {
  final aboveRect = tester.getRect(above);
  final belowRect = tester.getRect(below);
  return belowRect.top - aboveRect.bottom;
}

void main() {
  testWidgets('required markers and input typography follow field roles', (
    tester,
  ) async {
    await _pumpEventForm(
      tester,
      size: const Size(1200, 2400),
      repository: _emptyRepository(),
    );

    expect(find.text('Buat Event'), findsOneWidget);
    expect(find.text('* Wajib diisi'), findsOneWidget);
    expect(find.text('Nama event *'), findsOneWidget);
    expect(find.text('Kategori event *'), findsOneWidget);
    expect(find.text('Nama penyelenggara yang ditampilkan *'), findsOneWidget);
    expect(find.text('Kontak penyelenggara (email/telepon) *'), findsOneWidget);
    expect(find.text('Mulai *'), findsOneWidget);
    expect(find.text('Selesai *'), findsOneWidget);
    expect(find.text('Belum diatur'), findsNWidgets(2));
    expect(find.text('Format event *'), findsOneWidget);
    expect(find.text('Alamat lokasi *'), findsOneWidget);
    expect(find.text('Tautan online *'), findsNothing);
    expect(find.text('Nama lengkap *'), findsOneWidget);
    expect(find.text('Email *'), findsOneWidget);
    expect(find.text('Zona waktu *'), findsNothing);
    expect(find.text('Deskripsi *'), findsNothing);
    expect(find.text('URL poster (opsional) *'), findsNothing);

    final titleField = find.byKey(const Key('event-title-field'));
    final inputTheme = Theme.of(tester.element(titleField))
        .inputDecorationTheme;
    expect(inputTheme.labelStyle?.fontSize, AppTheme.fontSizeBody);
    expect(inputTheme.labelStyle?.fontWeight, FontWeight.w400);
    expect(inputTheme.contentPadding?.vertical, 32);
    expect(tester.getSize(titleField).height, greaterThanOrEqualTo(56));
    for (final key in <Key>[
      const Key('event-start-tile'),
      const Key('event-end-tile'),
    ]) {
      final dateInput = tester.widget<TextField>(
        find.descendant(of: find.byKey(key), matching: find.byType(TextField)),
      );
      expect(dateInput.readOnly, isTrue);
      expect(dateInput.onTap, isNotNull);
      expect(
        tester.getSize(find.byKey(key)).height,
        tester.getSize(titleField).height,
      );
    }
    final descriptionDecorator = _inputDecoration('Deskripsi');
    final posterDecorator = _inputDecoration('URL poster (opsional)');
    expect(
      tester
          .widget<InputDecorator>(descriptionDecorator)
          .decoration
          .alignLabelWithHint,
      isTrue,
    );
    final descriptionInput = find
        .ancestor(of: descriptionDecorator, matching: find.byType(TextField))
        .first;
    final descriptionField = tester.widget<TextField>(descriptionInput);
    expect(descriptionField.textAlignVertical, TextAlignVertical.top);
    expect(tester.getSize(descriptionInput).height, greaterThan(56));
    expect(
      _gapBetween(tester, descriptionDecorator, posterDecorator),
      closeTo(12, 0.01),
    );
    expect(
      _gapBetween(
        tester,
        posterDecorator,
        find.byKey(const Key('event-organizer-field')),
      ),
      closeTo(12, 0.01),
    );
    expect(
      _gapBetween(
        tester,
        find.byKey(const Key('event-end-tile')),
        find.byKey(const Key('event-timezone-field')),
      ),
      closeTo(12, 0.01),
    );
    final dropdownKeys = <Key>[
      const Key('event-category-field'),
      const Key('event-timezone-field'),
      const Key('event-format-field'),
    ];
    for (final key in dropdownKeys) {
      final dropdown = tester.widget<DropdownButton<String>>(
        find.descendant(
          of: find.byKey(key),
          matching: find.byType(DropdownButton<String>),
        ),
      );
      expect(dropdown.style?.fontWeight, FontWeight.w400);
      expect(
        tester.getSize(find.byKey(key)).height,
        tester.getSize(titleField).height,
      );
    }

    await tester.tap(find.text('Offline'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Online').last);
    await tester.pumpAndSettle();
    expect(find.text('Alamat lokasi *'), findsNothing);
    expect(find.text('Tautan online *'), findsOneWidget);

    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hybrid').last);
    await tester.pumpAndSettle();
    expect(find.text('Alamat lokasi *'), findsOneWidget);
    expect(find.text('Tautan online *'), findsOneWidget);
  });

  testWidgets('form fields use available width on desktop and mobile', (
    tester,
  ) async {
    final repository = _emptyRepository();
    await _pumpEventForm(
      tester,
      size: const Size(1200, 2400),
      repository: repository,
    );
    final desktopFieldWidth = tester
        .getSize(find.byKey(const Key('event-title-field')))
        .width;
    expect(desktopFieldWidth, inInclusiveRange(330, 370));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpEventForm(
      tester,
      size: const Size(768, 1024),
      repository: repository,
    );
    final tabletFieldWidth = tester
        .getSize(find.byKey(const Key('event-title-field')))
        .width;
    expect(tabletFieldWidth, greaterThan(330));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.physicalSize = const Size(390, 2400);
    await _pumpEventForm(
      tester,
      size: const Size(390, 2400),
      repository: repository,
    );
    final mobileFieldWidth = tester
        .getSize(find.byKey(const Key('event-title-field')))
        .width;
    expect(mobileFieldWidth, greaterThan(300));
    expect(
      _gapBetween(
        tester,
        find.byKey(const Key('event-title-field')),
        find.byKey(const Key('event-category-field')),
      ),
      closeTo(12, 0.01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('attendee field dialog marks only currently required inputs', (
    tester,
  ) async {
    await _pumpEventForm(
      tester,
      size: const Size(1200, 2400),
      repository: _emptyRepository(),
    );

    await tester.tap(find.text('Tambah field'));
    await tester.pumpAndSettle();

    expect(find.text('Label pertanyaan *'), findsOneWidget);
    expect(find.text('Kunci field *'), findsOneWidget);
    expect(find.text('Tipe field *'), findsOneWidget);
    expect(find.text('Opsi (pisahkan dengan koma) *'), findsNothing);
    final questionField = find.byType(TextField).first;
    final dialogInputTheme = Theme.of(tester.element(questionField))
        .inputDecorationTheme;
    expect(dialogInputTheme.labelStyle?.fontWeight, FontWeight.w400);
    expect(tester.getSize(questionField).height, greaterThanOrEqualTo(56));

    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilihan (dropdown)').last);
    await tester.pumpAndSettle();

    expect(find.text('Opsi (pisahkan dengan koma) *'), findsOneWidget);
    expect(find.text('Wajib diisi *'), findsNothing);
  });

  testWidgets('creating a valid draft still saves through the injected mock', (
    tester,
  ) async {
    final repository = _emptyRepository();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(AuthService()),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const Key('open-event-form'),
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => EventFormScreen(
                        repository: repository,
                        ownerId: 'owner-test',
                      ),
                    ),
                  ),
                  child: const Text('Buka form'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-event-form')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('event-title-field')),
      'Workshop Sintetis',
    );
    await tester.enterText(
      find.byKey(const Key('event-organizer-field')),
      'Penyelenggara Uji',
    );
    await tester.enterText(
      find.byKey(const Key('event-contact-field')),
      'uji@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('event-location-field')),
      'Aula',
    );

    await _confirmDateTime(tester, const Key('event-start-tile'));
    expect(find.text('Belum diatur'), findsOneWidget);
    await _confirmDateTime(
      tester,
      const Key('event-end-tile'),
      nextMonth: true,
    );
    expect(find.text('Belum diatur'), findsNothing);

    await tester.tap(find.byKey(const Key('event-save-draft-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('open-event-form')), findsOneWidget);
    final savedEvents = await repository.listEvents(ownerId: 'owner-test');
    expect(savedEvents, hasLength(1));
    expect(savedEvents.single.title, 'Workshop Sintetis');
    expect(savedEvents.single.location, 'Aula');
  });
}

Future<void> _confirmDateTime(
  WidgetTester tester,
  Key tileKey, {
  bool nextMonth = false,
}) async {
  await tester.tap(find.byKey(tileKey));
  await tester.pumpAndSettle();

  if (nextMonth) {
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1').first);
    await tester.pumpAndSettle();
  }

  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}
