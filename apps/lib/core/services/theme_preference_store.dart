/// Penyimpanan preferensi tema pengguna.
///
/// Memakai `flutter_secure_storage` yang sudah menjadi dependensi aplikasi
/// (pola sama dengan [SessionService]) sehingga tidak menambah dependensi baru.
/// Di Web, paket ini memerlukan secure context; bila penyimpanan tidak tersedia
/// nilai tetap tersimpan di memori selama aplikasi berjalan agar tampilan tidak
/// kembali ke tema default pada sesi tersebut.
library;

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ThemePreferenceStore {
  ThemePreferenceStore._();
  static final ThemePreferenceStore instance = ThemePreferenceStore._();

  static const String _key = 'theme_mode';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// Salinan di memori; juga menjadi nilai yang sudah dimuat sehingga
  /// pembacaan berulang tidak menyentuh platform channel.
  ThemeMode? _cached;

  ThemeMode? get cachedMode => _cached;

  /// Membaca preferensi tersimpan; default Light Mode bila belum pernah dipilih.
  Future<ThemeMode> readMode() async {
    if (_cached != null) return _cached!;
    try {
      // Penyimpanan tidak boleh menahan frame pertama aplikasi: bila platform
      // channel lambat/tidak tersedia, gunakan default Light Mode.
      final value = await _storage
          .read(key: _key)
          .timeout(const Duration(seconds: 2));
      _cached = _decode(value);
    } catch (_) {
      // Secure storage tidak tersedia (mis. Web non-secure context) atau lambat.
    }
    return _cached ?? ThemeMode.light;
  }

  /// Menyimpan preferensi tema.
  Future<void> saveMode(ThemeMode mode) async {
    _cached = mode;
    try {
      await _storage.write(key: _key, value: _encode(mode));
    } catch (_) {
      // Nilai tetap berlaku selama aplikasi berjalan (lihat dokumentasi kelas).
    }
  }

  static ThemeMode? _decode(String? value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => null,
  };

  static String _encode(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };
}
