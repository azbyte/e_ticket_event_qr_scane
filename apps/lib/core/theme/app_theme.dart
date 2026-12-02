import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../navigation/app_page_transitions.dart';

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

  // Brand & Primary Palette
  static const Color primaryColor = Color(0xFFC94426); // Terracotta Red
  static const Color primaryDarkColor = Color(0xFFA8351C); // Deep Terracotta
  static const Color secondaryColor = Color(0xFF1E1E1E); // Charcoal Black

  // Neutral Surfaces & Typography
  static const Color surfaceColor = Color(0xFFF6F6F6); // Soft Alabaster
  static const Color pureWhite = Color(0xFFFFFFFF); // Pure White
  static const Color subtleGray = Color(0xFFE2E2E2); // Subtle Gray
  static const Color warmLightGray = Color(0xFFEAEAEA); // Warm Light Gray
  static const Color softTerracottaBg = Color(0xFFFDF3F1); // Krem Lembut
  static const Color offBlack = Color(0xFF181818); // Off-Black
  static const Color slateGray = Color(0xFF7A7A7A); // Slate Gray
  static const Color ashGray = Color(0xFFA8A8A8); // Ash Gray

  /// Kanvas hangat untuk halaman ber-ornamen (Dashboard Organizer).
  ///
  /// Referensi desain memakai off-white hangat (#FEFBFA) sehingga glow oranye
  /// di latar menyatu tanpa terlihat sebagai kotak putih. Nilai ini hanya
  /// dipakai sebagai latar halaman yang memintanya; tema global tidak berubah.
  static const Color warmCanvas = Color(0xFFFEFBFA);

  /// Latar pill aksi sekunder di atas permukaan putih (mis. tombol `Kelola`).
  ///
  /// Versi peach dari identitas terracotta agar tombol terbaca sebagai aksi
  /// lembut, sesuai referensi desain dashboard.
  static const Color softPeachBg = Color(0xFFFDE8D7);

  // Semantic Status Colors
  static const Color errorColor = Color(0xFFE03E3E); // Crimson Rose
  static const Color softRedBg = Color(0xFFFDF2F2); // Soft Crimson bg
  static const Color successColor = Color(0xFF2E8B57); // Emerald Green
  static const Color softGreenBg = Color(0xFFE8F5EE); // Soft Emerald bg
  static const Color warningColor = Color(0xFFD97706); // Warm Amber
  static const Color softAmberBg = Color(0xFFFEF3C7); // Soft Amber bg

  // ---------------------------------------------------------------------
  // Gradasi identitas (hitam → oranye)
  // ---------------------------------------------------------------------

  /// Ujung gradasi paling terang: oranye hangat hasil campuran warna utama
  /// dengan amber tema, sehingga tetap satu keluarga warna.
  static final Color brightAccent = Color.lerp(
    primaryColor,
    warningColor,
    0.85,
  )!;

  /// Gradasi identitas: hitam pekat → terracotta → oranye terang.
  ///
  /// Dipakai header autentikasi, header kartu acara, dan elemen identitas lain
  /// agar definisi gradasi hanya ada di satu tempat.
  static final LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[
      offBlack,
      offBlack,
      primaryDarkColor,
      primaryColor,
      brightAccent,
    ],
    stops: const <double>[0, 0.18, 0.48, 0.78, 1],
  );

  /// Gradasi tombol/aksi utama: hitam → terracotta → oranye terang.
  ///
  /// Arah horizontal dipakai agar teks putih tetap kontras pada seluruh
  /// panjang tombol.
  static final LinearGradient actionGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[offBlack, primaryDarkColor, brightAccent],
    stops: const <double>[0, 0.55, 1],
  );

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: Brightness.light,
      primary: primaryColor,
      onPrimary: pureWhite,
      primaryContainer: softTerracottaBg,
      onPrimaryContainer: primaryColor,
      secondary: secondaryColor,
      onSecondary: pureWhite,
      secondaryContainer: warmLightGray,
      onSecondaryContainer: offBlack,
      surface: pureWhite,
      onSurface: offBlack,
      onSurfaceVariant: slateGray,
      outline: subtleGray,
      outlineVariant: subtleGray,
      error: errorColor,
      onError: pureWhite,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceColor,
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
      appBarTheme: const AppBarTheme(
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
          side: const BorderSide(color: subtleGray, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: subtleGray,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: pureWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: fontSizeButton,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: pureWhite,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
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
          side: const BorderSide(color: subtleGray),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: fontSizeButton,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          textStyle: const TextStyle(
            fontSize: fontSizeButton,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: pureWhite,
        splashColor: primaryDarkColor,
        elevation: 2,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: secondaryColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryColor,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: pureWhite);
          }
          return const IconThemeData(color: ashGray);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              color: pureWhite,
              fontSize: fontSizeLabel,
              fontWeight: FontWeight.w600,
              height: 1.35,
            );
          }
          return const TextStyle(
            color: ashGray,
            fontSize: fontSizeLabel,
            fontWeight: FontWeight.w500,
            height: 1.35,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: pureWhite,
        labelStyle: const TextStyle(
          color: slateGray,
          fontSize: fontSizeLabel,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
        hintStyle: const TextStyle(
          color: ashGray,
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w400,
          height: 1.35,
        ),
        helperStyle: const TextStyle(
          color: slateGray,
          fontSize: fontSizeCaption,
          fontWeight: FontWeight.w400,
          height: 1.45,
        ),
        errorStyle: const TextStyle(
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
          borderSide: const BorderSide(color: subtleGray),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: subtleGray),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: errorColor),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: errorColor, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: warmLightGray,
        selectedColor: softTerracottaBg,
        side: const BorderSide(color: subtleGray),
        labelStyle: const TextStyle(
          color: offBlack,
          fontSize: fontSizeCaption,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        secondaryLabelStyle: const TextStyle(
          color: primaryColor,
          fontSize: fontSizeCaption,
          fontWeight: FontWeight.w600,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      tabBarTheme: const TabBarThemeData(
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
        backgroundColor: pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shadowColor: offBlack.withValues(alpha: 0.45),
        titleTextStyle: const TextStyle(
          fontSize: fontSizeCardHeading,
          fontWeight: FontWeight.w600,
          height: 1.3,
        ),
        contentTextStyle: const TextStyle(
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w400,
          height: 1.5,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: offBlack.withValues(alpha: 0.14), width: 1.2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: pureWhite,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: pureWhite,
        modalBarrierColor: const Color(0xA6101010),
        elevation: 24,
        modalElevation: 24,
        shadowColor: offBlack.withValues(alpha: 0.45),
        showDragHandle: true,
        dragHandleColor: ashGray,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: offBlack.withValues(alpha: 0.12), width: 1),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 14,
        shadowColor: offBlack.withValues(alpha: 0.35),
        textStyle: const TextStyle(
          fontSize: fontSizeBody,
          fontWeight: FontWeight.w400,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: offBlack.withValues(alpha: 0.12), width: 1),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: pureWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 24,
        shadowColor: offBlack.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: offBlack.withValues(alpha: 0.14), width: 1.2),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: pureWhite,
        elevation: 24,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: offBlack.withValues(alpha: 0.14), width: 1.2),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: primaryColor,
        textColor: offBlack,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: warmLightGray,
        contentTextStyle: const TextStyle(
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
}
