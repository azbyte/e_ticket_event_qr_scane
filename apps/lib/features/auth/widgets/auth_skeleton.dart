/// Placeholder skeleton untuk halaman login.
///
/// Prinsip modul ini: **bukan** tata letak skeleton yang baru, melainkan
/// halaman login yang sama dengan isi visualnya diganti blok placeholder.
/// Seluruh kerangka (header bergradasi + gelombang, area formulir yang dapat
/// di-scroll, batas lebar kolom, padding, dan jarak antar elemen) berasal dari
/// `AuthShell` yang juga dipakai halaman login sebenarnya — lihat
/// `AuthShell.skeleton`.
///
/// Setiap placeholder di sini **mengukur teks nyata** memakai `TextPainter`
/// dengan `TextStyle` dan `textScaler` yang identik, lalu menempati kotak
/// baris-per-baris hasil pengukuran itu. Karena itu tinggi total placeholder
/// sama dengan tinggi teks aslinya (termasuk ketika teks membungkus menjadi
/// beberapa baris pada layar sempit), sehingga tidak ada pergeseran tata letak
/// ketika halaman asli muncul.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_wordmark.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import 'auth_form_widgets.dart';
import 'auth_shell.dart';
import 'auth_visuals.dart';

/// Ukuran dan gaya bersama placeholder login.
///
/// Angka di sini **disalin dari definisi komponen aslinya** agar kedua state
/// memakai dimensi yang sama:
/// - isian: `AuthVisuals.fieldRadius`, `contentPadding` 18/17, border 1.4,
///   ikon prefix 20 (lihat `AuthTextField`).
/// - tombol: `AuthVisuals.primaryButtonHeight` (54) dengan radius pill.
/// - tautan: `TextButton` tinggi minimum 40 + padding horizontal 6 (lihat
///   `login_screen.dart` dan `AuthFooterLink`).
abstract final class AuthSkeletonSizes {
  /// Padding isi `AuthTextField` (horizontal 18, vertikal 17).
  static const EdgeInsets fieldPadding = EdgeInsets.symmetric(
    horizontal: 18,
    vertical: 17,
  );

  /// Lebar border isian autentikasi.
  static const double fieldBorderWidth = 1.4;

  /// Ukuran ikon prefix isian (`Icon(size: 20)`).
  static const double fieldIconSize = 20;

  /// Jarak ikon prefix ke teks di dalam isian.
  static const double fieldIconGap = 12;

  /// Tinggi minimum `TextButton` tautan autentikasi.
  static const double linkMinHeight = 40;

  /// Padding horizontal `TextButton` tautan autentikasi.
  static const double linkHorizontalPadding = 6;
}

/// Nada warna batang skeleton menurut permukaan tempat ia berada.
abstract final class AuthSkeletonTones {
  /// Batang di atas gradasi gelap header (wordmark, kalimat pendukung,
  /// ilustrasi). Memakai putih transparan agar terbaca di Mode Terang maupun
  /// Mode Gelap, karena token `surfaceMuted` akan menyatu dengan header gelap.
  static Color get onBrandBar => AppTheme.onBrand.withValues(alpha: 0.22);
}

/// Metrik teks nyata hasil pengukuran `TextPainter`.
class AuthTextMetrics {
  const AuthTextMetrics(this.lineHeights, this.lineWidths);

  /// Tinggi tiap baris (logical px).
  final List<double> lineHeights;

  /// Lebar tiap baris (logical px).
  final List<double> lineWidths;

  /// True bila teks tidak menghasilkan satu baris pun.
  bool get isEmpty => lineHeights.isEmpty;

  /// Gaya efektif sebuah teks: gaya eksplisit **digabung dengan
  /// `DefaultTextStyle`** persis seperti yang dilakukan widget `Text`.
  ///
  /// Ini krusial untuk akurasi piksel: `Text` mewarisi `fontFamily`, `height`,
  /// dan ukuran dasar dari `DefaultTextStyle` (tema aplikasi). Tanpa
  /// penggabungan ini, pengukuran memakai font default yang berbeda sehingga
  /// lebar/tinggi placeholder tidak sama dengan teks aslinya.
  static TextStyle resolveStyle(BuildContext context, TextStyle style) =>
      DefaultTextStyle.of(context).style.merge(style);

  /// Mengukur [text] pada lebar maksimum [maxWidth].
  ///
  /// [maxLines] dan [ellipsis] harus sama dengan yang dipakai teks aslinya agar
  /// pemotongan baris ikut diperhitungkan.
  static AuthTextMetrics measure(
    BuildContext context, {
    required String text,
    required TextStyle style,
    required double maxWidth,
    int? maxLines,
    bool ellipsis = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: resolveStyle(context, style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: maxLines,
      ellipsis: ellipsis ? '…' : null,
    )..layout(maxWidth: maxWidth.isFinite ? maxWidth : double.infinity);

    final metrics = painter.computeLineMetrics();
    return AuthTextMetrics(
      <double>[for (final metric in metrics) metric.height],
      <double>[for (final metric in metrics) metric.width],
    );
  }

  /// Tinggi satu baris teks untuk [style] (dipakai isian & tautan).
  static double lineHeight(BuildContext context, TextStyle style) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: 'Ag', style: resolveStyle(context, style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    return painter.preferredLineHeight;
  }

  /// Lebar teks satu baris (tanpa pembungkusan) untuk [style].
  static double lineWidth(BuildContext context, String text, TextStyle style) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: text, style: resolveStyle(context, style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    return painter.width;
  }
}

/// Placeholder satu blok teks: satu batang per baris nyata.
///
/// Lebar tiap batang mengikuti lebar baris hasil pengukuran, sehingga siluet
/// paragraf tetap menyerupai teks aslinya (baris terakhir lebih pendek) tanpa
/// mengubah tinggi total.
class AuthTextSkeleton extends StatelessWidget {
  const AuthTextSkeleton({
    super.key,
    required this.text,
    required this.style,
    this.maxLines,
    this.ellipsis = false,
    this.color,
  });

  /// Teks nyata yang diukur (tidak dirender).
  final String text;

  /// Gaya tipografi teks nyata.
  final TextStyle style;

  final int? maxLines;
  final bool ellipsis;

  /// Warna batang; `null` mengikuti token skeleton tema.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = AuthTextMetrics.measure(
          context,
          text: text,
          style: style,
          maxWidth: constraints.maxWidth,
          maxLines: maxLines,
          ellipsis: ellipsis,
        );
        if (metrics.isEmpty) return const SizedBox.shrink();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (var index = 0; index < metrics.lineHeights.length; index++)
              SkeletonBox(
                width: math.max(metrics.lineWidths[index], 6),
                height: metrics.lineHeights[index],
                radius: math.min(6, metrics.lineHeights[index] / 3),
                color: color,
              ),
          ],
        );
      },
    );
  }
}

/// Placeholder yang memakai *ghost layout*: komponen asli dirender transparan
/// untuk **menentukan ukuran kotak secara pasti**, lalu ditimpa satu blok
/// skeleton berukuran sama.
///
/// Teknik ini dipakai untuk elemen yang ukurannya ditentukan oleh tipografi
/// internal Flutter (mis. `TextButton` yang menggabungkan `textStyle` tema
/// dengan gaya tombol). Mengukur ulang dengan `TextPainter` berisiko selisih
/// sub-piksel; dengan ghost layout, kotak placeholder **identik menurut
/// konstruksi** karena berasal dari widget asli yang sama.
///
/// Ghost tidak terlihat (opacity 0), tidak dapat disentuh, dan tidak dibacakan
/// pembaca layar.
class AuthGhostBox extends StatelessWidget {
  const AuthGhostBox({
    super.key,
    required this.ghost,
    this.barInset = EdgeInsets.zero,
    this.barRadius = 5,
    this.barColor,
  });

  /// Komponen asli yang menentukan ukuran kotak (dirender transparan).
  final Widget ghost;

  /// Inset blok skeleton di dalam kotak (mis. menghindari padding tombol).
  final EdgeInsets barInset;

  final double barRadius;

  /// Warna batang; `null` mengikuti token skeleton tema.
  final Color? barColor;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        IgnorePointer(
          child: ExcludeSemantics(child: Opacity(opacity: 0, child: ghost)),
        ),
        Positioned.fill(
          child: Padding(
            padding: barInset,
            child: SkeletonBox(
              width: double.infinity,
              height: double.infinity,
              radius: barRadius,
              color: barColor,
            ),
          ),
        ),
      ],
    );
  }
}

/// Placeholder wordmark header: satu batang seukuran teks `E Ticket.` asli.
///
/// Memakai ghost layout dari `BrandWordmark` itu sendiri, sehingga lebar dan
/// tingginya sama persis dengan wordmark nyata pada header gelap.
class AuthWordmarkSkeleton extends StatelessWidget {
  const AuthWordmarkSkeleton({super.key, required this.fontSize});

  /// `metrics.brandTitleFontSize` — sama dengan `BrandWordmark(fontSize:)`.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return AuthGhostBox(
      barRadius: 4,
      barColor: AuthSkeletonTones.onBrandBar,
      ghost: BrandWordmark(fontSize: fontSize, color: AppTheme.pureWhite),
    );
  }
}

/// Placeholder ilustrasi tiket pada header.
///
/// Memakai ukuran kotak yang **persis** sama dengan `TicketIllustration`
/// (`metrics.illustrationSize`), sehingga posisi kolom teks di sebelahnya dan
/// tinggi header tidak berubah saat ilustrasi asli dirender.
class AuthIllustrationSkeleton extends StatelessWidget {
  const AuthIllustrationSkeleton({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: SkeletonBox(
        width: size,
        height: size,
        radius: size * 0.22,
        color: AuthSkeletonTones.onBrandBar,
      ),
    );
  }
}

/// Placeholder satu isian autentikasi.
///
/// Tinggi isian berasal dari `InputDecorator` dengan `contentPadding`, radius,
/// dan lebar border yang **sama** dengan `AuthTextField`, dengan isi berupa
/// ikon 20 px + satu baris teks setinggi teks asli. Karena tinggi konten
/// dihitung dari `max(ikon, tinggi teks)` pada kedua state, tinggi isian
/// skeleton identik dengan isian nyata pada font apa pun.
class AuthFieldSkeleton extends StatelessWidget {
  const AuthFieldSkeleton({super.key, this.fieldKey});

  /// Key struktural yang sama dengan isian asli (`AuthTextField.fieldKey`),
  /// dipakai pengujian untuk membandingkan geometri kedua state.
  final Key? fieldKey;

  /// Gaya teks isian nyata (lihat `AuthTextField`).
  static const TextStyle fieldTextStyle = TextStyle(
    fontSize: AppTheme.fontSizeBody,
    fontWeight: FontWeight.w500,
  );

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AuthVisuals.fieldRadius),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    final double textLine = AuthTextMetrics.lineHeight(context, fieldTextStyle);
    // Tinggi konten isian asli hanya ditentukan oleh tinggi baris teks: ikon
    // prefix dirender di dalam area teks (tidak menambah tinggi). Karena itu
    // baris skeleton dikunci ke `textLine`, dan ikon placeholder dibatasi agar
    // tidak melebihi tinggi tersebut pada layar dengan skala teks kecil.
    final double iconSize = math.min(AuthSkeletonSizes.fieldIconSize, textLine);

    return Container(
      key: fieldKey,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AuthVisuals.fieldRadius),
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          filled: true,
          fillColor: AppTheme.skeletonBase,
          contentPadding: AuthSkeletonSizes.fieldPadding,
          border: _border(
            Colors.transparent,
            AuthSkeletonSizes.fieldBorderWidth,
          ),
          enabledBorder: _border(
            Colors.transparent,
            AuthSkeletonSizes.fieldBorderWidth,
          ),
        ),
        child: SizedBox(
          height: textLine,
          child: Row(
            children: <Widget>[
              SkeletonBox(width: iconSize, height: iconSize, radius: 6),
              const SizedBox(width: AuthSkeletonSizes.fieldIconGap),
              Expanded(child: SkeletonBox(height: textLine, radius: 5)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder tombol utama autentikasi (gradasi hitam→oranye, bentuk pill).
///
/// Tinggi dan radius diambil dari `AuthVisuals.primaryButtonHeight` yang juga
/// dipakai `AuthPrimaryButton`, sehingga tombol asli menempati ruang yang sama.
class AuthButtonSkeleton extends StatelessWidget {
  const AuthButtonSkeleton({super.key, this.buttonKey});

  /// Key struktural yang sama dengan tombol asli (`AuthPrimaryButton.buttonKey`).
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: buttonKey,
      height: AuthVisuals.primaryButtonHeight,
      decoration: BoxDecoration(
        color: AppTheme.skeletonBase,
        borderRadius: BorderRadius.circular(
          AuthVisuals.primaryButtonHeight / 2,
        ),
      ),
    );
  }
}

/// Placeholder tautan `Lupa Password?`.
///
/// Memakai ghost layout dari `TextButton` asli (gaya, padding, dan
/// `minimumSize` yang sama seperti di `login_screen.dart`), sehingga lebar dan
/// tinggi placeholder identik dengan tautan nyata — termasuk perilaku rata
/// kanan yang bergantung pada lebar label.
class AuthLinkSkeleton extends StatelessWidget {
  const AuthLinkSkeleton({super.key, required this.text, this.linkKey});

  /// Label tautan nyata (dipakai ghost, tidak terlihat).
  final String text;

  /// Key struktural yang sama dengan tautan asli di `login_screen.dart`.
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return AuthGhostBox(
      key: linkKey,
      barInset: const EdgeInsets.symmetric(
        horizontal: AuthSkeletonSizes.linkHorizontalPadding,
      ),
      ghost: TextButton(
        onPressed: () {},
        style: TextButton.styleFrom(
          foregroundColor: AppTheme.primaryColor,
          padding: const EdgeInsets.symmetric(
            horizontal: AuthSkeletonSizes.linkHorizontalPadding,
          ),
          minimumSize: const Size(0, AuthSkeletonSizes.linkMinHeight),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(
            fontSize: AppTheme.fontSizeLabel,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Text(text),
      ),
    );
  }
}

/// Isi formulir login dalam bentuk placeholder.
///
/// Urutan dan jarak elemen **disalin dari `login_screen.dart`**: isian
/// identitas → 14 → isian password → jarak 4 + tautan rata kanan → slot banner
/// error (tinggi 0 saat tidak ada pesan) → 18 → tombol utama → slot bagian
/// sosial (kosong selama Google Sign-In belum terintegrasi). Dengan begitu
/// tinggi total kolom formulir sama dengan formulir asli.
class LoginFormSkeleton extends StatelessWidget {
  const LoginFormSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat halaman masuk',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const AuthFieldSkeleton(fieldKey: Key('login-identity-field')),
          const SizedBox(height: 14),
          const AuthFieldSkeleton(fieldKey: Key('login-password-field')),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: AuthLinkSkeleton(
                text: 'Lupa Password?',
                linkKey: Key('login-forgot-password-link'),
              ),
            ),
          ),
          // Slot banner error: tinggi 0 pada kedua state, sehingga jarak ke
          // tombol tidak berubah.
          const AuthErrorBanner(),
          const SizedBox(height: 18),
          const AuthButtonSkeleton(buttonKey: Key('login-submit-button')),
          const AuthSocialSection(),
        ],
      ),
    );
  }
}

/// Tautan bawah `Belum punya akun? Daftar Sekarang` dalam bentuk placeholder.
///
/// Memakai `Wrap` yang sama dengan `AuthFooterLink`, dengan lebar tiap bagian
/// hasil pengukuran teks nyata sehingga komposisi tengahnya identik.
class LoginFooterSkeleton extends StatelessWidget {
  const LoginFooterSkeleton({super.key});

  static const String _question = 'Belum punya akun?';
  static const String _action = 'Daftar Sekarang';

  @override
  Widget build(BuildContext context) {
    // Ghost layout: `AuthFooterLink` asli dirender transparan untuk menentukan
    // pembungkusan (`Wrap`) dan ukuran tiap bagian, lalu ditimpa dua blok
    // skeleton. Karena ukurannya berasal dari widget asli, tinggi baris dan
    // perpindahan baris (1 atau 2 baris) selalu sama dengan halaman login.
    return SkeletonBlock(
      announce: false,
      child: AuthGhostBox(
        key: const Key('login-footer'),
        barInset: EdgeInsets.zero,
        ghost: AuthFooterLink(
          question: _question,
          action: _action,
          onPressed: () {},
        ),
      ),
    );
  }
}

/// Layar login dalam state memuat.
///
/// Bukan tata letak baru: seluruh kerangka berasal dari `AuthShell.skeleton`
/// yang memakai pohon widget, metrik, padding, dan perilaku scroll yang sama
/// dengan `LoginScreen`. Yang diganti hanya isi visualnya, sehingga tidak ada
/// pergeseran tata letak saat halaman login sebenarnya tampil.
class LoginSkeleton extends StatelessWidget {
  const LoginSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthShell.skeleton(
      form: LoginFormSkeleton(),
      footer: LoginFooterSkeleton(),
    );
  }
}
