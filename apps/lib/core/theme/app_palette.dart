/// Design token warna terpusat untuk Light Mode dan Dark Mode.
///
/// Satu instance [AppPalette] mendeskripsikan satu skema warna lengkap
/// berdasarkan **fungsi** (background, surface, text, border, primary, status),
/// bukan berdasarkan nama warna. [AppTheme] hanya membangun `ThemeData` dari
/// token ini, sehingga Light Mode dan Dark Mode memakai struktur, dimensi,
/// radius, dan tipografi yang sama persis — hanya nilainya yang berbeda.
///
/// [light] memakai nilai yang sudah dipakai aplikasi sejak awal sehingga
/// Light Mode tidak berubah. [dark] adalah adaptasi gelap hangat dari skema
/// yang sama: kanvas hampir hitam kecokelatan, permukaan bertingkat, teks
/// terang, dan aksen terracotta yang sedikit dinaikkan kontrasnya.
library;

import 'package:flutter/material.dart' show Brightness, Color;

class AppPalette {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceMuted,
    required this.neutral,
    required this.neutralStrong,
    required this.neutralDeep,
    required this.neutralSoft,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.onBrand,
    required this.primary,
    required this.primaryEmphasis,
    required this.primarySoft,
    required this.accentSoft,
    required this.brandInk,
    required this.scrim,
    required this.error,
    required this.errorSoft,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.shadow,
    required this.glow,
    required this.glowAlphaScale,
    required this.qrSurface,
    required this.qrInk,
    required this.brandGradientColors,
    required this.brandGradientStops,
    required this.actionGradientColors,
    required this.actionGradientStops,
  });

  final Brightness brightness;

  /// Latar halaman standar (`Scaffold`).
  final Color background;

  /// Kanvas hangat halaman ber-ornamen (Dashboard/Dashboard Admin).
  final Color canvas;

  /// Permukaan konten: kartu, AppBar, input, bottom navigation sheet.
  final Color surface;

  /// Permukaan yang menumpang di atas [surface]: dialog, popup, menu, sheet.
  final Color surfaceElevated;

  /// Permukaan redup: chip, isian nonaktif, snackbar, skeleton.
  final Color surfaceMuted;

  /// Abu-abu netral untuk teks/ikon tersier dan garis tipis.
  final Color neutral;

  /// Netral kuat untuk teks sekunder yang lebih tegas.
  final Color neutralStrong;

  /// Netral paling gelap untuk teks/ikon yang hampir identitas.
  final Color neutralDeep;

  /// Latar abu-abu sangat muda untuk kolom/heks yang dinetralkan.
  final Color neutralSoft;

  /// Garis pemisah dan border standar.
  final Color border;

  /// Border lebih tegas untuk dialog/sheet/popup.
  final Color borderStrong;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// Teks/ikon di atas permukaan gelap identitas (gradasi hitam → oranye).
  final Color onBrand;

  final Color primary;

  /// Varian aksen untuk teks penekanan (kontras terhadap permukaan aktif).
  final Color primaryEmphasis;

  /// Latar lembut beraksen terracotta (chip terpilih, ikon berlatar).
  final Color primarySoft;

  /// Latar lembut oranye/peach (pill aksi sekunder).
  final Color accentSoft;

  /// Panel gelap identitas: header drawer, bottom navigation, sidebar.
  final Color brandInk;

  /// Lapisan gelap transparan di atas foto poster/tipe tiket.
  final Color scrim;

  final Color error;
  final Color errorSoft;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;

  /// Warna dasar bayangan kartu/dialog.
  final Color shadow;

  /// Warna ornamen glow kanvas halaman.
  final Color glow;

  /// Pengali opacity ornamen kanvas; Mode Gelap memakai nilai jauh lebih kecil
  /// agar glow tidak menyilaukan.
  final double glowAlphaScale;

  /// Permukaan dan tinta kode QR. Selalu putih di atas hitam agar QR tetap
  /// terbaca pemindai pada kedua mode.
  final Color qrSurface;
  final Color qrInk;

  final List<Color> brandGradientColors;
  final List<double> brandGradientStops;
  final List<Color> actionGradientColors;
  final List<double> actionGradientStops;

  bool get isDark => brightness == Brightness.dark;

  // ---------------------------------------------------------------------
  // Token skeleton loading
  //
  // Dihitung dari token netral yang sudah ada (bukan warna baru) sehingga
  // Light Mode dan Dark Mode otomatis memakai kontras yang sesuai tanpa
  // menambah nilai warna identitas. [skeletonBase] sama dengan
  // [surfaceMuted] — permukaan redup yang memang dipakai untuk placeholder —
  // sedangkan [skeletonHighlight] adalah kilau shimmer yang hanya sedikit
  // lebih terang agar animasi terasa halus, bukan menyala.
  // ---------------------------------------------------------------------

  /// Warna dasar blok skeleton (placeholder konten yang sedang dimuat).
  Color get skeletonBase => surfaceMuted;

  /// Warna kilau shimmer yang disapukan di atas [skeletonBase].
  ///
  /// Sengaja **transparan** (bukan warna solid) karena `ShaderMask` memakainya
  /// dengan `BlendMode.srcATop`: area di luar pita tetap memakai warna aslinya,
  /// sehingga permukaan kartu/border tidak ikut berubah menjadi abu-abu.
  /// Mode Terang memakai putih transparan tinggi sehingga kilau hanya
  /// mengangkat satu tingkat dari abu-abu muda dan praktis tak terlihat di atas
  /// kartu putih; Mode Gelap memakai putih transparan rendah agar tidak
  /// menyilaukan di kanvas gelap.
  Color get skeletonHighlight =>
      isDark ? const Color(0x1FFFFFFF) : const Color(0xB3FFFFFF);

  /// Warna hasil sapuan shimmer di atas [skeletonBase] (untuk pengujian/preview).
  Color get skeletonShimmer =>
      Color.alphaBlend(skeletonHighlight, skeletonBase);

  /// Skema Light Mode — nilai identik dengan tampilan aplikasi sebelum tema
  /// ganda ditambahkan, sehingga Light Mode tidak berubah.
  static const AppPalette light = AppPalette(
    brightness: Brightness.light,
    background: Color(0xFFF6F6F6),
    canvas: Color(0xFFFEFBFA),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEAEAEA),
    neutral: Color(0xFF9E9E9E),
    neutralStrong: Color(0xFF616161),
    neutralDeep: Color(0xFF424242),
    neutralSoft: Color(0xFFF5F5F5),
    border: Color(0xFFE2E2E2),
    borderStrong: Color(0x24181818),
    textPrimary: Color(0xFF181818),
    textSecondary: Color(0xFF7A7A7A),
    textMuted: Color(0xFFA8A8A8),
    onBrand: Color(0xFFFFFFFF),
    primary: Color(0xFFC94426),
    primaryEmphasis: Color(0xFFA8351C),
    primarySoft: Color(0xFFFDF3F1),
    accentSoft: Color(0xFFFDE8D7),
    brandInk: Color(0xFF1E1E1E),
    scrim: Color(0xFF181818),
    error: Color(0xFFE03E3E),
    errorSoft: Color(0xFFFDF2F2),
    success: Color(0xFF2E8B57),
    successSoft: Color(0xFFE8F5EE),
    warning: Color(0xFFD97706),
    warningSoft: Color(0xFFFEF3C7),
    shadow: Color(0xFF181818),
    glow: Color(0xFFFD9A55),
    glowAlphaScale: 1,
    qrSurface: Color(0xFFFFFFFF),
    qrInk: Color(0xFF181818),
    brandGradientColors: <Color>[
      Color(0xFF181818),
      Color(0xFF181818),
      Color(0xFFA8351C),
      Color(0xFFC94426),
      Color(0xFFD76F0B),
    ],
    brandGradientStops: <double>[0, 0.18, 0.48, 0.78, 1],
    actionGradientColors: <Color>[
      Color(0xFF181818),
      Color(0xFFA8351C),
      Color(0xFFD76F0B),
    ],
    actionGradientStops: <double>[0, 0.55, 1],
  );

  /// Skema Dark Mode: keluarga warna yang sama (terracotta + charcoal hangat),
  /// dengan permukaan bertingkat agar hierarchy visual tetap terbaca.
  static const AppPalette dark = AppPalette(
    brightness: Brightness.dark,
    background: Color(0xFF111013),
    canvas: Color(0xFF141216),
    surface: Color(0xFF1B191E),
    surfaceElevated: Color(0xFF231F26),
    surfaceMuted: Color(0xFF27232B),
    neutral: Color(0xFFA39CA8),
    neutralStrong: Color(0xFFCFC8D4),
    neutralDeep: Color(0xFFE2DCE5),
    neutralSoft: Color(0xFF221F26),
    border: Color(0xFF332E38),
    borderStrong: Color(0x3DFFFFFF),
    textPrimary: Color(0xFFF5F2F4),
    textSecondary: Color(0xFFB7B0BC),
    textMuted: Color(0xFF8C8592),
    onBrand: Color(0xFFFFFFFF),
    primary: Color(0xFFD4532F),
    primaryEmphasis: Color(0xFFF08A6A),
    primarySoft: Color(0xFF3A211B),
    accentSoft: Color(0xFF43291E),
    brandInk: Color(0xFF16141A),
    scrim: Color(0xFF0B0A0D),
    error: Color(0xFFFF6B6B),
    errorSoft: Color(0xFF3A1E1E),
    success: Color(0xFF52C98A),
    successSoft: Color(0xFF17301F),
    warning: Color(0xFFF2B33D),
    warningSoft: Color(0xFF3A2C12),
    shadow: Color(0xFF000000),
    glow: Color(0xFFFF8A4C),
    glowAlphaScale: 0.3,
    qrSurface: Color(0xFFFFFFFF),
    qrInk: Color(0xFF181818),
    brandGradientColors: <Color>[
      Color(0xFF0E0D10),
      Color(0xFF0E0D10),
      Color(0xFF8F2E19),
      Color(0xFFD4532F),
      Color(0xFFD76F0B),
    ],
    brandGradientStops: <double>[0, 0.18, 0.48, 0.78, 1],
    actionGradientColors: <Color>[
      Color(0xFF0E0D10),
      Color(0xFF8F2E19),
      Color(0xFFD76F0B),
    ],
    actionGradientStops: <double>[0, 0.55, 1],
  );
}
