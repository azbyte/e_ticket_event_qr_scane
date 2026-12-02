import 'package:e_ticket_event_qr_scane/core/services/theme_preference_store.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_palette.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';
import 'package:e_ticket_event_qr_scane/core/widgets/theme_mode_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    // Palet global direset agar test lain tetap memakai Light Mode.
    AppTheme.applyPalette(AppPalette.light);
  });

  test('palet terang mempertahankan nilai desain yang sudah ada', () {
    expect(AppPalette.light.brightness, Brightness.light);
    expect(AppPalette.light.primary, const Color(0xFFC94426));
    expect(AppPalette.light.surface, const Color(0xFFFFFFFF));
    expect(AppPalette.light.background, const Color(0xFFF6F6F6));
    expect(AppPalette.light.canvas, const Color(0xFFFEFBFA));
    expect(AppPalette.light.textPrimary, const Color(0xFF181818));
  });

  test('palet gelap mengadaptasi keluarga warna yang sama', () {
    final dark = AppPalette.dark;
    expect(dark.brightness, Brightness.dark);

    // Latar gelap, bukan hitam pekat, dan permukaan lebih terang dari latar
    // sehingga kartu tetap terbaca sebagai lapisan terpisah.
    expect(dark.background.computeLuminance(), lessThan(0.03));
    expect(
      dark.surface.computeLuminance(),
      greaterThan(dark.background.computeLuminance()),
    );
    expect(
      dark.surfaceElevated.computeLuminance(),
      greaterThan(dark.surface.computeLuminance()),
    );

    // Teks utama terang dan kontras terhadap permukaan.
    expect(dark.textPrimary.computeLuminance(), greaterThan(0.80));

    // Aksen tetap oranye terracotta: kanal merah paling dominan.
    expect(dark.primary.r, greaterThan(dark.primary.g));
    expect(dark.primary.g, greaterThan(dark.primary.b));
  });

  test('tema dibangun dari palet yang sesuai brightness', () {
    expect(AppTheme.lightTheme.brightness, Brightness.light);
    expect(AppTheme.darkTheme.brightness, Brightness.dark);
    expect(AppTheme.lightTheme.scaffoldBackgroundColor, AppPalette.light.background);
    expect(AppTheme.darkTheme.scaffoldBackgroundColor, AppPalette.dark.background);
    expect(AppTheme.darkTheme.colorScheme.surface, AppPalette.dark.surface);
  });

  testWidgets('pergantian tema membangun ulang halaman yang sedang terbuka', (
    tester,
  ) async {
    final provider = ThemeProvider(initialMode: ThemeMode.light);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeProvider>.value(
        value: provider,
        child: Consumer<ThemeProvider>(
          builder: (context, _, _) => MaterialApp(
            theme: AppTheme.theme,
            themeAnimationDuration: Duration.zero,
            home: Scaffold(
              body: ColoredBox(
                key: const Key('surface-probe'),
                color: AppTheme.pureWhite,
                child: const Text('Halaman aktif'),
              ),
            ),
          ),
        ),
      ),
    );

    Color? probeColor() =>
        tester.widget<ColoredBox>(find.byKey(const Key('surface-probe'))).color;

    expect(probeColor(), AppPalette.light.surface);
    expect(
      Theme.of(tester.element(find.byKey(const Key('surface-probe')))).brightness,
      Brightness.light,
    );

    await provider.setMode(ThemeMode.dark);
    await tester.pump();

    // Halaman yang sama (tanpa reload/navigasi) sudah memakai permukaan gelap.
    expect(probeColor(), AppPalette.dark.surface);
    expect(
      Theme.of(tester.element(find.byKey(const Key('surface-probe')))).brightness,
      Brightness.dark,
    );
    expect(find.text('Halaman aktif'), findsOneWidget);

    await provider.setMode(ThemeMode.light);
    await tester.pump();

    expect(probeColor(), AppPalette.light.surface);
  });

  test('pilihan tema tersimpan dan dipulihkan saat aplikasi dibuka lagi', () async {
    final store = ThemePreferenceStore.instance;
    final provider = ThemeProvider(initialMode: ThemeMode.light);

    await provider.setMode(ThemeMode.dark);
    expect(provider.isDark, isTrue);
    expect(store.cachedMode, ThemeMode.dark);
    provider.dispose();

    // Simulasi pembukaan aplikasi berikutnya: `main.dart` membaca preferensi
    // tersimpan lalu meneruskannya ke MyApp.
    final restored = ThemeProvider(
      initialMode: store.cachedMode ?? ThemeMode.light,
    );
    expect(restored.mode, ThemeMode.dark);
    expect(restored.palette.isDark, isTrue);
    restored.dispose();

    await store.saveMode(ThemeMode.light);
    expect(store.cachedMode, ThemeMode.light);
  });

  testWidgets('kontrol tema mengganti palet aktif lewat ikon matahari/bulan', (
    tester,
  ) async {
    final provider = ThemeProvider(initialMode: ThemeMode.light);
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<ThemeProvider>.value(
        value: provider,
        child: Consumer<ThemeProvider>(
          builder: (context, _, _) => MaterialApp(
            theme: AppTheme.theme,
            themeAnimationDuration: Duration.zero,
            home: Scaffold(
              body: Center(
                child: SizedBox(width: 320, child: ThemeModeToggle()),
              ),
            ),
          ),
        ),
      ),
    );

    expect(provider.mode, ThemeMode.light);
    expect(find.byIcon(Icons.wb_sunny), findsOneWidget);

    await tester.tap(find.byKey(const Key('theme-toggle-dark')));
    await tester.pump();

    expect(provider.mode, ThemeMode.dark);
    expect(provider.isDark, isTrue);
    expect(find.byIcon(Icons.dark_mode), findsOneWidget);

    await tester.tap(find.byKey(const Key('theme-toggle-light')));
    await tester.pump();

    expect(provider.mode, ThemeMode.light);
    expect(provider.palette, AppPalette.light);
  });

  test('mode sistem mengikuti brightness perangkat', () {
    final provider = ThemeProvider(initialMode: ThemeMode.system);
    addTearDown(provider.dispose);

    final platformIsDark =
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    expect(provider.isDark, platformIsDark);
  });
}
