import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app.dart';
import 'core/services/theme_preference_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    // Tautan pendaftaran publik yang dibagikan Organizer berbentuk
    // `{APP_PUBLIC_URL}/e/{eventId}` tanpa `#`. Tanpa path URL strategy,
    // Flutter Web membaca route dari fragment sehingga path `/e/...` diabaikan
    // dan pengguna berakhir di halaman login. Path strategy membuat browser
    // benar-benar memakai `/e/{eventId}` sebagai route aplikasi.
    usePathUrlStrategy();
  }
  // Preferensi tema dibaca sebelum frame pertama agar aplikasi tidak sempat
  // tampil terang lalu berganti ke gelap saat dibuka kembali (menghindari
  // flash warna pada Tahap 4).
  final ThemeMode initialThemeMode = await ThemePreferenceStore.instance
      .readMode();
  runApp(MyApp(initialThemeMode: initialThemeMode));
}
