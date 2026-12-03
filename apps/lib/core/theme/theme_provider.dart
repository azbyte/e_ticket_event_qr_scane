/// State pemilihan tema untuk seluruh aplikasi.
///
/// Tugasnya:
/// 1. menyimpan mode pilihan pengguna (Light/Dark/System) secara persisten,
/// 2. menetapkan palet aktif di [AppTheme] sehingga seluruh token warna
///    mengikuti tema yang dipilih,
/// 3. memaksa seluruh widget tree yang sedang aktif membangun ulang agar
///    pergantian tema berlaku seketika tanpa reload halaman.
///
/// Mode `system` mengikuti brightness perangkat dan ikut menyesuaikan saat
/// pengaturan perangkat berubah (lihat [didChangePlatformBrightness]).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../services/theme_preference_store.dart';
import 'app_palette.dart';
import 'app_theme.dart';

class ThemeProvider extends ChangeNotifier with WidgetsBindingObserver {
  ThemeProvider({
    ThemeMode initialMode = ThemeMode.light,
    ThemePreferenceStore? store,
  }) : _mode = initialMode,
       _store = store ?? ThemePreferenceStore.instance {
    _platformIsDark =
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    WidgetsBinding.instance.addObserver(this);
    _applyPalette();
  }

  final ThemePreferenceStore _store;

  ThemeMode _mode;
  bool _platformIsDark = false;

  ThemeMode get mode => _mode;

  /// Palet yang sedang dipakai aplikasi.
  AppPalette get palette => AppTheme.activePalette;

  bool get isDark => palette.isDark;

  @override
  void didChangePlatformBrightness() {
    final isDark =
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    if (isDark == _platformIsDark) return;
    _platformIsDark = isDark;
    if (_mode != ThemeMode.system) return;
    _applyPalette();
    notifyListeners();
    rebuildAllElements();
  }

  /// Mengubah mode tema, menerapkannya langsung, lalu menyimpannya.
  ///
  /// Palet aktif dan pembangunan ulang tree dilakukan lebih dulu sehingga
  /// pergantian tema terasa seketika; penyimpanan preferensi berjalan di
  /// belakang dan kegagalannya tidak menahan tampilan.
  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _applyPalette();
    notifyListeners();
    rebuildAllElements();
    unawaited(_store.saveMode(mode));
  }

  void _applyPalette() {
    final bool useDark = switch (_mode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => _platformIsDark,
    };
    AppTheme.applyPalette(useDark ? AppPalette.dark : AppPalette.light);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Menandai seluruh elemen aktif agar membangun ulang pada frame berikutnya.
///
/// Token warna dibaca langsung dari [AppTheme] saat `build` (bukan melalui
/// `Theme.of`), sehingga halaman yang sudah terpasang di `Navigator` tidak
/// otomatis ikut membangun ulang saat palet berubah. Sapuan ini memaksa setiap
/// halaman, dialog, popup, dan bottom sheet yang sedang aktif membaca palet
/// baru pada frame yang sama — tanpa reload aplikasi dan tanpa kehilangan
/// state navigasi atau isian form.
void rebuildAllElements() {
  final Element? root = WidgetsBinding.instance.rootElement;
  if (root == null) return;

  void mark(Element element) {
    if (!element.mounted) return;
    element.markNeedsBuild();
    element.visitChildren(mark);
  }

  mark(root);
}
