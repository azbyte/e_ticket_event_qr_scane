import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../navigation/app_page_transitions.dart';
import 'app_palette.dart';

/// Central application theme.
///
/// Colors and typography are defined here so they stay consistent across
/// Android and Web (PRD section 7.1). Uses the Warm Editorial Terracotta &
/// Charcoal palette across the entire platform.
class AppTheme {
  AppTheme._();

  static const double fontSizeMicro = 10;
  static const double fontSizeCaption = 12;
  static const double fontSizeLabel = 13;
  static const double fontSizeBody = 14;
  static const double fontSizeButton = 14;
  static const double fontSizeBodyLarge = 16;
  static const double fontSizeCardHeading = 18;
  static const double fontSizeSectionHeading = 20;
  static const double fontSizePageTitle = 22;
  static const double fontSizeMetric = 24;
  static const double fontSizeDisplayMedium = 28;
  static const double fontSizeDisplayLarge = 32;

  // Central typography scale.
  // Existing layouts keep their dimensions; these styles only normalize text
  // hierarchy across Admin, Organizer, Staff, and public screens.
  static const TextTheme textTheme = TextTheme(
    displayLarge: TextStyle(
      fontSize: fontSizeDisplayLarge,
      fontWeight: FontWeight.w700,
      height: 1.15,
    ),
    displayMedium: TextStyle(
      fontSize: fontSizeDisplayMedium,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
    displaySmall: TextStyle(
      fontSize: fontSizeMetric,
      fontWeight: FontWeight.w700,
      height: 1.25,
    ),
    headlineLarge: TextStyle(
      fontSize: fontSizePageTitle,
      fontWeight: FontWeight.w600,
      height: 1.25,
    ),
    headlineMedium: TextStyle(
      fontSize: fontSizeSectionHeading,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    headlineSmall: TextStyle(
      fontSize: fontSizeCardHeading,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    titleLarge: TextStyle(
      fontSize: fontSizeCardHeading,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    titleMedium: TextStyle(
      fontSize: fontSizeBodyLarge,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    titleSmall: TextStyle(
      fontSize: fontSizeBody,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    bodyLarge: TextStyle(
      fontSize: fontSizeBodyLarge,
      fontWeight: FontWeight.w400,
      height: 1.5,
    ),
    bodyMedium: TextStyle(
      fontSize: fontSizeBody,
      fontWeight: FontWeight.w400,
      height: 1.5,
    ),
    bodySmall: TextStyle(
      fontSize: fontSizeLabel,
      fontWeight: FontWeight.w400,
      height: 1.45,
    ),
    labelLarge: TextStyle(
      fontSize: fontSizeBody,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    labelMedium: TextStyle(
      fontSize: fontSizeLabel,
      fontWeight: FontWeight.w500,
      height: 1.35,
    ),
    labelSmall: TextStyle(
      fontSize: fontSizeCaption,
      fontWeight: FontWeight.w400,
      height: 1.45,
    ),
  );

  // ---------------------------------------------------------------------
  // Palet aktif (design token)
  // ---------------------------------------------------------------------

  /// Palet yang sedang dipakai aplikasi.
  ///
  /// Nilainya diubah oleh `ThemeProvider` (lihat `core/theme/theme_provider.dart`)
  /// ketika pengguna mengganti tema. Seluruh token di bawah membaca palet ini,
  /// sehingga satu pergantian tema berlaku untuk semua halaman sekaligus.
  static AppPalette _active = AppPalette.light;

  /// Palet aktif (dipakai painter/dekorasi yang butuh beberapa token sekaligus).
  static AppPalette get activePalette => _active;

  /// Menetapkan palet aktif. Pemanggil wajib membangun ulang widget tree
  /// (lihat `ThemeProvider`) karena token dibaca saat `build`.
  static void applyPalette(AppPalette palette) {
    _active = palette;
  }

  /// `true` bila Mode Gelap sedang aktif.
  static bool get isDark => _active.isDark;

  // ---------------------------------------------------------------------
  // Token warna berdasarkan fungsi.
  //
  // Nama lama (pureWhite, offBlack, surfaceColor, ...) dipertahankan agar
  // seluruh halaman tidak perlu ditulis ulang, tetapi nilainya sekarang
  // mengikuti palet aktif sehingga otomatis menyesuaikan tema:
  //   pureWhite      → permukaan (kartu, AppBar, input, sheet)
  //   offBlack       → teks utama
  //   surfaceColor   → latar halaman
  //   subtleGray     → border/divider
  //   slateGray      → teks sekunder
  //   ashGray        → teks redup/placeholder
  //   warmLightGray  → permukaan redup (chip, isian nonaktif, snackbar)
  //   softTerracottaBg → latar aksen lembut
  //   warmCanvas     → kanvas hangat halaman ber-ornamen
  // Gunakan nama semantik di bawah untuk kode baru.
  // ---------------------------------------------------------------------

  /// Permukaan konten (kartu, AppBar, input, sheet).
  static Color get surface => _active.surface;

  /// Permukaan bertumpuk (dialog, popup, menu, date/time picker).
  static Color get surfaceElevated => _active.surfaceElevated;

  /// Permukaan redup (chip, isian nonaktif, snackbar).
  static Color get surfaceMuted => _active.surfaceMuted;

  /// Latar halaman standar.
  static Color get background => _active.background;

  /// Teks utama.
  static Color get textPrimary => _active.textPrimary;

  /// Teks sekunder.
  static Color get textSecondary => _active.textSecondary;

  /// Teks redup/placeholder.
  static Color get textMuted => _active.textMuted;

  /// Abu-abu netral (teks/ikon tersier, garis tipis).
  static Color get neutral => _active.neutral;

  /// Netral kuat untuk teks sekunder yang lebih tegas.
  static Color get neutralStrong => _active.neutralStrong;

  /// Netral paling gelap untuk teks/ikon yang hampir identitas.
  static Color get neutralDeep => _active.neutralDeep;

  /// Latar abu-abu sangat muda untuk area yang dinetralkan.
  static Color get neutralSoft => _active.neutralSoft;

  /// Garis pemisah/border standar.
  static Color get border => _active.border;

  /// Border tegas untuk dialog/sheet/popup.
  static Color get borderStrong => _active.borderStrong;

  /// Teks/ikon di atas permukaan gelap identitas (gradasi hitam → oranye).
  static Color get onBrand => _active.onBrand;

  /// Panel gelap identitas: header drawer, bottom navigation, sidebar.
  static Color get brandInk => _active.brandInk;

  /// Lapisan gelap transparan di atas foto poster.
  static Color get scrim => _active.scrim;

  /// Warna dasar bayangan.
  static Color get shadowBase => _active.shadow;

  /// Permukaan/tinta kode QR (selalu putih di atas hitam agar terbaca).
  static Color get qrSurface => _active.qrSurface;
  static Color get qrInk => _active.qrInk;

  /// Warna dasar blok skeleton loading (lihat [AppPalette.skeletonBase]).
  static Color get skeletonBase => _active.skeletonBase;

  /// Warna sapuan shimmer transparan (lihat [AppPalette.skeletonHighlight]).
  static Color get skeletonHighlight => _active.skeletonHighlight;

  /// Hasil sapuan shimmer di atas warna dasar skeleton.
  static Color get skeletonShimmer => _active.skeletonShimmer;

  // Alias kompatibilitas untuk kode yang sudah ada.
  static Color get primaryColor => _active.primary;
  static Color get primaryDarkColor => _active.primaryEmphasis;
  static Color get secondaryColor => _active.brandInk;
  static Color get surfaceColor => _active.background;
  static Color get pureWhite => _active.surface;
  static Color get subtleGray => _active.border;
  static Color get warmLightGray => _active.surfaceMuted;
  static Color get softTerracottaBg => _active.primarySoft;
  static Color get offBlack => _active.textPrimary;
  static Color get slateGray => _active.textSecondary;
  static Color get ashGray => _active.textMuted;
  static Color get warmCanvas => _active.canvas;
  static Color get softPeachBg => _active.accentSoft;
  static Color get errorColor => _active.error;
  static Color get softRedBg => _active.errorSoft;
  static Color get successColor => _active.success;
  static Color get softGreenBg => _active.successSoft;
  static Color get warningColor => _active.warning;
  static Color get softAmberBg => _active.warningSoft;

  // ---------------------------------------------------------------------
  // Gradasi identitas (hitam → oranye)
  // ---------------------------------------------------------------------

  /// Ujung gradasi paling terang: oranye hangat hasil campuran warna utama
  /// dengan amber tema. Nilainya sama pada kedua mode agar karakter gradasi
  /// identitas tidak berubah.
  static const Color brightAccent = Color(0xFFD76F0B);

  /// Gradasi identitas: hitam pekat → terracotta → oranye terang.
  ///
  /// Dipakai header autentikasi, header kartu acara, dan elemen identitas lain
  /// agar definisi gradasi hanya ada di satu tempat.
  static LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: _active.brandGradientColors,
    stops: _active.brandGradientStops,
  );

  /// Gradasi tombol/aksi utama: hitam → terracotta → oranye terang.
  ///
  /// Arah horizontal dipakai agar teks putih tetap kontras pada seluruh
  /// panjang tombol.
  static LinearGradient get actionGradient => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: _active.actionGradientColors,
    stops: _active.actionGradientStops,
  );

  /// Membangun `ThemeData` dari satu [AppPalette].
  ///
  /// Nama variabel lokal sengaja memakai nama token lama agar definisi
  /// komponen (AppBar, kartu, tombol, input, dialog, snackbar) tetap satu
  /// sumber dan tidak ditulis dua kali untuk Light/Dark.
  static ThemeData _buildTheme(AppPalette p) {
    final Color primaryColor = p.primary;
    final Color primaryDarkColor = p.primaryEmphasis;
    final Color secondaryColor = p.brandInk;
    final Color pureWhite = p.surface;
    final Color surfaceColor = p.background;
    final Color subtleGray = p.border;
    final Color warmLightGray = p.surfaceMuted;
    final Color softTerracottaBg = p.primarySoft;
    final Color offBlack = p.textPrimary;
    final Color slateGray = p.textSecondary;
    final Color ashGray = p.textMuted;
    final Color errorColor = p.error;
    final Color borderStrong = p.borderStrong;
    final Color shadowBase = p.shadow;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: p.brightness,
      primary: primaryColor,
      onPrimary: p.onBrand,
      primaryContainer: softTerracottaBg,
      onPrimaryContainer: p.primaryEmphasis,
      secondary: secondaryColor,
      onSecondary: p.onBrand,
      secondaryContainer: warmLightGray,
      onSecondaryContainer: offBlack,
      surface: pureWhite,
      onSurface: offBlack,
      onSurfaceVariant: slateGray,
      outline: subtleGray,
      outlineVariant: subtleGray,
      error: errorColor,
      onError: p.onBrand,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: colorScheme,
      canvasColor: pureWhite,
      scaffoldBackgroundColor: surfaceColor,
      iconTheme: IconThemeData(color: p.textPrimary),
      primaryIconTheme: IconThemeData(color: p.onBrand),
      fontFamily: 'Roboto',
      textTheme: textTheme,
      // Animasi perpindahan halaman yang konsisten untuk seluruh aplikasi.
      // MaterialPageRoute di semua layar otomatis memakai transisi ini tanpa
      // mengubah route, parameter, maupun nilai kembaliannya. iOS/macOS tetap
      // memakai transisi Cupertino agar gestur geser-untuk-kembali tidak hilang.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: AppPageTransitionsBuilder(),
          TargetPlatform.linux: AppPageTransitionsBuilder(),
          TargetPlatform.windows: AppPageTransitionsBuilder(),
          TargetPlatform.fuchsia: AppPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: pureWhite,
        foregroundColor: offBlack,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: offBlack),
        titleTextStyle: TextStyle(
          color: offBlack,
          fontSize: fontSizePageTitle,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
        shape: Border(bottom: BorderSide(color: subtleGray, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: subtleGray, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: subtleGray,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: p.onBrand,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: TextStyle(
            fontSize: fontSizeButton,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: p.onBrand,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: TextStyle(
            fontSize: fontSizeButton,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: pureWhite,
          foregroundColor: offBlack,
          side: BorderSide(color: subtleGray),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: TextStyle(
            fontSize: fontSizeButton,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          textStyle: TextStyle(
            fontSize: fontSizeButton,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: p.onBrand,
        splashColor: primaryDarkColor,
        elevation: 2,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: secondaryColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryColor,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: pureWhite);
          }
          return IconThemeData(color: ashGray);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          if (states.contains(WidgetState.selected)) {
            return TextStyle(
              color: p.onBrand,
              fontSize: fontSizeLabel,
              fontWeight: FontWeight.w600,
              height: 1.35,
            );
          }
          return TextStyle(
            color: ashGray,
            fontSize: fontSizeLabel,
            fontWeight: FontWeight.w500,
            height: 1.35,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // Light: putih di atas kartu putih (dibedakan border). Dark: satu lapis
        // lebih terang dari kartu agar isian tidak menyatu dengan permukaan.
        fillColor: p.isDark ? p.surfaceElevated : pureWhite,
        labelStyle: TextStyle(
          color: slateGray,
          fontSize: fontSizeLabel,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
        hintStyle: TextStyle(
          color: ashGray,
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w400,
          height: 1.35,
        ),
        helperStyle: TextStyle(
          color: slateGray,
          fontSize: fontSizeCaption,
          fontWeight: FontWeight.w400,
          height: 1.45,
        ),
        errorStyle: TextStyle(
          color: errorColor,
          fontSize: fontSizeCaption,
          fontWeight: FontWeight.w400,
          height: 1.45,
        ),
        prefixIconColor: slateGray,
        suffixIconColor: slateGray,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: subtleGray),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: subtleGray),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: errorColor, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: warmLightGray,
        selectedColor: softTerracottaBg,
        side: BorderSide(color: subtleGray),
        labelStyle: TextStyle(
          color: offBlack,
          fontSize: fontSizeCaption,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        secondaryLabelStyle: TextStyle(
          color: primaryColor,
          fontSize: fontSizeCaption,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primaryColor,
        unselectedLabelColor: slateGray,
        indicatorColor: primaryColor,
        dividerColor: subtleGray,
        labelStyle: TextStyle(
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        unselectedLabelStyle: TextStyle(
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shadowColor: shadowBase.withValues(alpha: 0.45),
        titleTextStyle: TextStyle(
          fontSize: fontSizeCardHeading,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        contentTextStyle: TextStyle(
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w400,
          height: 1.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderStrong, width: 1.2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.surfaceElevated,
        modalBarrierColor: shadowBase.withValues(alpha: 0.65),
        elevation: 24,
        modalElevation: 24,
        shadowColor: shadowBase.withValues(alpha: 0.45),
        showDragHandle: true,
        dragHandleColor: ashGray,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: borderStrong, width: 1),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 14,
        shadowColor: shadowBase.withValues(alpha: 0.35),
        textStyle: TextStyle(
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w400,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderStrong, width: 1),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shadowColor: shadowBase.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderStrong, width: 1.2),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: p.surfaceElevated,
        elevation: 24,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderStrong, width: 1.2),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: primaryColor,
        textColor: offBlack,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: warmLightGray,
        contentTextStyle: TextStyle(
          color: offBlack,
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w400,
          height: 1.45,
        ),
        actionTextColor: primaryDarkColor,
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  /// Tema Light Mode (dipakai test dan sebagai acuan desain).
  static final ThemeData lightTheme = _buildTheme(AppPalette.light);

  /// Tema Dark Mode.
  static final ThemeData darkTheme = _buildTheme(AppPalette.dark);

  /// Tema yang sesuai palet aktif.
  ///
  /// `MaterialApp` memakai tema ini sebagai `theme` sehingga brightness,
  /// ColorScheme, dan komponen framework selalu sejalan dengan token warna
  /// yang dibaca widget (lihat `ThemeProvider`).
  static ThemeData get theme => _active.isDark ? darkTheme : lightTheme;
}
