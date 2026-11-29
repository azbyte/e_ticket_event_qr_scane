import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Kesiapan integrasi eksternal pada halaman autentikasi.
///
/// Nilai ini sengaja `false`: proyek belum memiliki paket `google_sign_in`
/// maupun endpoint verifikasi token Google di backend. Tombol Google hanya
/// boleh dirender setelah integrasi benar-benar tersedia, sehingga tidak ada
/// tombol dekoratif yang terlihat berfungsi tetapi tidak melakukan apa pun.
/// Setelah plugin + endpoint tersedia, ubah menjadi `true` dan teruskan handler
/// nyata ke `AuthSocialSection.onGooglePressed`.
class AuthCapabilities {
  AuthCapabilities._();

  /// Apakah Google Sign-In sudah terintegrasi penuh (klien + verifikasi server).
  static const bool googleSignIn = false;
}

/// Aksen visual khusus halaman autentikasi (Login, Register, Lupa Password).
///
/// Seluruh warna diturunkan dari [AppTheme] agar identitas aplikasi tidak
/// berubah: charcoal pekat → terracotta → oranye hangat. Tidak ada warna
/// global yang diubah dan tidak ada token baru di luar kebutuhan gradasi
/// header/tombol autentikasi.
class AuthVisuals {
  AuthVisuals._();

  /// Ujung gradasi yang lebih terang (oranye hangat) hasil campuran warna
  /// utama proyek dengan amber tema, sehingga tetap satu keluarga warna.
  ///
  /// Nilainya berasal dari [AppTheme] agar identitas gradasi hanya didefinisikan
  /// sekali dan dipakai bersama header autentikasi serta dashboard.
  static Color get brightAccent => AppTheme.brightAccent;

  /// Gradasi hitam → oranye untuk header autentikasi.
  ///
  /// Hitam pekat di sudut kiri atas bertransisi ke terracotta lalu oranye
  /// terang di kanan bawah, sesuai komposisi desain referensi. Arah diagonal
  /// dipakai agar gradasi tetap terbaca baik pada header ponsel yang pendek
  /// maupun pada header web yang lebar (gradasi horizontal menyisakan area
  /// hitam terlalu panjang pada layar lebar).
  static LinearGradient get brandGradient => AppTheme.brandGradient;

  /// Gradasi tombol utama: hitam pekat di kiri → oranye terang di kanan agar
  /// teks putih tetap kontras pada seluruh panjang tombol.
  static LinearGradient get buttonGradient => AppTheme.actionGradient;

  /// Latar isian input: krem hangat dari token proyek (bukan warna baru).
  static const Color fieldFill = AppTheme.softTerracottaBg;

  /// Tinggi tombol utama autentikasi (bentuk pill).
  static const double primaryButtonHeight = 54;

  /// Radius input berbentuk pill.
  static const double fieldRadius = 26;

  // ---------------------------------------------------------------------
  // Breakpoint responsif
  // ---------------------------------------------------------------------

  /// Di atas lebar/tinggi ini layout memakai skala "lebar": header lebih
  /// tinggi, ilustrasi lebih besar, dan kolom formulir lebih lega.
  static const double wideLayoutMinWidth = 900;
  static const double wideLayoutMinHeight = 560;

  /// Lebar maksimum kolom formulir agar input tidak melebar di layar besar.
  static const double narrowFormMaxWidth = 480;
  static const double wideFormMaxWidth = 520;

  /// `true` bila layar cukup lebar dan cukup tinggi untuk skala lebar.
  static bool useWideLayout(Size size) =>
      size.width >= wideLayoutMinWidth && size.height >= wideLayoutMinHeight;

  /// Layar pendek/sempit memakai jarak dan tipografi yang lebih ringkas agar
  /// formulir tetap terjangkau tanpa memotong elemen.
  static bool isCompact(Size size) => size.height < 700 || size.width < 360;

  // ---------------------------------------------------------------------
  // Skala tipografi proporsional
  // ---------------------------------------------------------------------

  /// Ukuran acuan desain (logical px). Semua ukuran font dasar di bawah
  /// ditetapkan pada ukuran layar ini lalu diskalakan mengikuti layar nyata.
  static const double textReferenceSize = 390;

  /// Batas skala agar teks tidak terlalu kecil di HP mungil maupun terlalu
  /// besar di tablet/web. Rentangnya sengaja sempit supaya proporsi antar
  /// perangkat tetap konsisten dan teks isi tidak turun di bawah ~13 px.
  static const double minTextScale = 0.90;
  static const double maxTextScale = 1.15;

  /// Ukuran font dasar (pada [textReferenceSize]) sebelum diskalakan.
  static const double brandTitleBaseFontSize = 27;
  static const double brandSubtitleBaseFontSize = 13.5;
  static const double pageTitleBaseFontSize = 28;

  /// Menghitung faktor skala tipografi dari ukuran layar.
  ///
  /// Memakai sisi terpendek layar sebagai proksi ukuran fisik perangkat: HP
  /// 320 px mendapat teks lebih kecil, 430 px lebih besar, sedangkan ponsel
  /// landscape tidak tiba-tiba mendapat teks raksasa hanya karena lebarnya.
  /// Nilainya dibatasi [minTextScale]–[maxTextScale] supaya tablet/web tidak
  /// sekadar memperbesar seluruh komponen.
  static double textScaleFor(Size size) {
    final double shortestSide = math.min(size.width, size.height);
    return (shortestSide / textReferenceSize)
        .clamp(minTextScale, maxTextScale)
        .toDouble();
  }

  /// Menggabungkan skala aksesibilitas pengguna dengan skala proporsional layar.
  ///
  /// [userScaler] adalah `MediaQuery.textScaler` perangkat (mis. 1.3 karena
  /// pengaturan ukuran teks sistem). Pengaturan tersebut tetap dihormati —
  /// hasilnya bukan penimpaan — lalu dibatasi agar teks tetap muat di ruang
  /// yang tersedia.
  static TextScaler resolveTextScaler(TextScaler userScaler, double textScale) {
    // Faktor efektif pengguna diukur pada ukuran teks isi (14 px) agar tetap
    // benar untuk penskalaan non-linear platform.
    const double sample = 14;
    final double userFactor = userScaler.scale(sample) / sample;
    return TextScaler.linear(
      (userFactor * textScale).clamp(0.85, 2.0).toDouble(),
    );
  }

  /// Menghitung seluruh ukuran layout halaman autentikasi dari ukuran viewport.
  ///
  /// Tidak ada tinggi header, ukuran ilustrasi, atau jarak yang dipatok untuk
  /// satu ukuran HP saja: semuanya diturunkan dari [size] (area yang tersedia
  /// setelah keyboard) dan [topInset] (status bar/notch).
  ///
  /// [keyboardInset] dipakai untuk mengecilkan header secara proporsional saat
  /// keyboard terbuka sehingga formulir tetap mendapat ruang cukup.
  static AuthLayoutMetrics layoutFor(
    Size size, {
    double topInset = 0,
    double keyboardInset = 0,
    double windowHeight = 0,
  }) {
    final double width = size.width;
    final double height = size.height;
    final double window = windowHeight > 0 ? windowHeight : height;
    final bool wide = useWideLayout(size);
    final bool compact = isCompact(size);

    // Jarak tepi horizontal mengikuti lebar layar (320 px … desktop).
    final double gutter = width < 360 ? 16 : (width < 420 ? 20 : 24);

    // --- Header -------------------------------------------------------
    final double fraction = wide ? 0.38 : (compact ? 0.30 : 0.34);
    final double maxHeader = height * (wide ? 0.46 : 0.44);
    final double minHeader = wide ? 240 : (compact ? 112 : 164);
    double headerHeight = math.max(
      height * fraction,
      math.min(minHeader, maxHeader),
    );
    headerHeight = math.min(headerHeight, maxHeader);
    // Keyboard terbuka: header menyusut hingga 45 % agar area formulir lega.
    final double keyboardFactor = (keyboardInset / math.max(window, 1))
        .clamp(0.0, 1.0)
        .toDouble();
    headerHeight *= 1 - 0.45 * keyboardFactor;

    final double waveDepth = (height * 0.02)
        .clamp(10.0, wide ? 30.0 : 24.0)
        .toDouble();
    final double headerBottomPadding = waveDepth * 2 + 12;
    // Status bar/notch tidak boleh menghabiskan ruang konten header.
    final double effectiveTopInset = math.min(
      math.max(0, topInset),
      math.max(0.0, headerHeight - 64),
    );
    final double headerContentHeight = math.max(
      0.0,
      headerHeight - effectiveTopInset - 14 - headerBottomPadding,
    );

    final bool denseHeader = headerHeight < 100;
    double illustration = wide
        ? math.min(headerHeight * 0.45, width * 0.14)
        : headerHeight * 0.42;
    illustration = illustration.clamp(48.0, wide ? 260.0 : 150.0).toDouble();
    illustration = math.min(illustration, headerContentHeight - 6);
    if (denseHeader || illustration < 40) illustration = 0;

    // Skala tipografi proporsional layar (lihat [textScaleFor]).
    final double textScale = textScaleFor(size);

    // Ukuran font di sini adalah ukuran DASAR sebelum `textScaler` diterapkan
    // oleh [AuthShell]. Batas atasnya dibagi `textScale` agar ukuran efektif
    // tetap muat ketika header menyusut (keyboard terbuka / landscape).
    final double brandTitleCap =
        math.max(headerContentHeight * 0.42, 12) / textScale;
    final double brandSubtitleCap =
        math.max(headerContentHeight * 0.24, 8) / textScale;
    final double brandTitle = math.min(brandTitleBaseFontSize, brandTitleCap);
    final double brandSubtitle = math.min(
      brandSubtitleBaseFontSize,
      brandSubtitleCap,
    );

    return AuthLayoutMetrics(
      size: size,
      wide: wide,
      compact: compact,
      denseHeader: denseHeader,
      textScale: textScale,
      headerHeight: headerHeight,
      topInset: effectiveTopInset,
      waveDepth: waveDepth,
      headerBottomPadding: headerBottomPadding,
      illustrationSize: illustration,
      brandTitleFontSize: brandTitle,
      brandSubtitleFontSize: brandSubtitle,
      titleFontSize: pageTitleBaseFontSize,
      gutter: gutter,
      formMaxWidth: wide ? wideFormMaxWidth : narrowFormMaxWidth,
      brandContentMaxWidth: wide ? 1040 : 620,
      bodyTopPadding: compact ? 20 : 28,
    );
  }
}

/// Ukuran layout halaman autentikasi hasil [AuthVisuals.layoutFor].
///
/// Nilainya sudah memperhitungkan lebar/tinggi layar, status bar, dan keyboard
/// sehingga widget tidak perlu memakai angka tetap per perangkat.
class AuthLayoutMetrics {
  const AuthLayoutMetrics({
    required this.size,
    required this.wide,
    required this.compact,
    required this.denseHeader,
    required this.textScale,
    required this.headerHeight,
    required this.topInset,
    required this.waveDepth,
    required this.headerBottomPadding,
    required this.illustrationSize,
    required this.brandTitleFontSize,
    required this.brandSubtitleFontSize,
    required this.titleFontSize,
    required this.gutter,
    required this.formMaxWidth,
    required this.brandContentMaxWidth,
    required this.bodyTopPadding,
  });

  /// Ukuran area yang tersedia (sudah dikurangi keyboard).
  final Size size;

  /// Layar lebar (tablet lanskap, web).
  final bool wide;

  /// Layar pendek/sempit: jarak dan tipografi lebih ringkas.
  final bool compact;

  /// Header terlalu pendek untuk ilustrasi + kalimat pendukung.
  final bool denseHeader;

  /// Faktor skala tipografi proporsional layar (0.90–1.15).
  ///
  /// Diterapkan lewat `MediaQuery.textScaler` sehingga seluruh teks halaman
  /// autentikasi — termasuk input, tombol, pesan error, dan tautan — ikut
  /// proporsional tanpa perlu mengatur ulang setiap `TextStyle`.
  final double textScale;

  final double headerHeight;
  final double topInset;
  final double waveDepth;
  final double headerBottomPadding;

  /// `0` berarti ilustrasi disembunyikan karena ruang header tidak cukup.
  final double illustrationSize;

  final double brandTitleFontSize;
  final double brandSubtitleFontSize;
  final double titleFontSize;
  final double gutter;
  final double formMaxWidth;
  final double brandContentMaxWidth;
  final double bodyTopPadding;
}

/// Ilustrasi tiket digital pada header autentikasi.
///
/// Proyek belum memiliki aset ilustrasi tiket, sehingga ilustrasi dibuat
/// dengan `CustomPainter` (tanpa aset eksternal/dependency baru) memakai warna
/// tema: kertas tiket krem dan aksen terracotta.
class TicketIllustration extends StatelessWidget {
  const TicketIllustration({super.key, this.size = 100});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      // Ilustrasi dibiarkan sedikit melewati kotaknya untuk kesan melayang,
      // tetapi tetap dipotong agar tidak memanjang keluar header.
      child: ClipRect(
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            // Cahaya lembut di belakang tiket agar ilustrasi menyatu dengan header.
            Container(
              width: size * 0.95,
              height: size * 0.95,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    AppTheme.pureWhite.withValues(alpha: 0.22),
                    AppTheme.pureWhite.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            // Bayangan lembut di bawah tiket memberi kesan melayang.
            Positioned(
              bottom: size * 0.13,
              child: Container(
                width: size * 0.6,
                height: size * 0.14,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppTheme.offBlack.withValues(alpha: 0.35),
                      blurRadius: size * 0.11,
                      spreadRadius: size * 0.015,
                    ),
                  ],
                ),
              ),
            ),
            // Tiket kedua di belakang sebagai aksen kedalaman.
            Transform.rotate(
              angle: 0.3,
              child: Container(
                width: size * 0.44,
                height: size * 0.3,
                decoration: BoxDecoration(
                  color: AppTheme.pureWhite.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            Transform.rotate(
              angle: -0.26,
              child: SizedBox(
                width: size * 0.86,
                height: size * 0.52,
                child: CustomPaint(
                  painter: _TicketPainter(
                    paper: AppTheme.softAmberBg,
                    accent: AppTheme.primaryColor,
                  ),
                ),
              ),
            ),
            // Kilau kecil di sekitar tiket.
            Positioned(
              top: size * 0.02,
              right: size * 0.08,
              child: Icon(
                Icons.auto_awesome,
                size: size * 0.16,
                color: AppTheme.pureWhite,
              ),
            ),
            Positioned(
              bottom: size * 0.12,
              left: 0,
              child: Icon(
                Icons.auto_awesome,
                size: size * 0.12,
                color: AppTheme.pureWhite.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketPainter extends CustomPainter {
  const _TicketPainter({required this.paper, required this.accent});

  final Color paper;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTWH(0, 0, size.width, size.height);
    final ticket = RRect.fromRectAndRadius(
      body,
      Radius.circular(size.height * 0.16),
    );

    // Sobekan tiket di kiri dan kanan (dikurangi dari bentuk tiket).
    final notchRadius = size.height * 0.13;
    final notches = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(body.left, body.center.dy),
          radius: notchRadius,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(body.right, body.center.dy),
          radius: notchRadius,
        ),
      );
    final shape = Path.combine(
      PathOperation.difference,
      Path()..addRRect(ticket),
      notches,
    );

    canvas.drawPath(shape, Paint()..color = paper);
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.height * 0.02
        ..color = accent.withValues(alpha: 0.25),
    );

    // Garis perforasi putus-putus pemisah sobekan.
    final perforationX = body.left + body.width * 0.72;
    final dashPaint = Paint()
      ..color = accent.withValues(alpha: 0.5)
      ..strokeWidth = size.height * 0.045
      ..strokeCap = StrokeCap.round;
    final dash = size.height * 0.1;
    final gap = size.height * 0.09;
    final endY = body.bottom - body.height * 0.18;
    var y = body.top + body.height * 0.18;
    while (y < endY) {
      canvas.drawLine(
        Offset(perforationX, y),
        Offset(perforationX, math.min(y + dash, endY)),
        dashPaint,
      );
      y += dash + gap;
    }

    // Bintang sebagai identitas tiket acara.
    canvas.drawPath(
      _starPath(
        Offset(body.left + body.width * 0.36, body.center.dy),
        size.height * 0.2,
      ),
      Paint()..color = accent,
    );
  }

  Path _starPath(Offset center, double radius) {
    final path = Path();
    const points = 5;
    for (var i = 0; i < points * 2; i++) {
      final r = i.isEven ? radius : radius * 0.46;
      final angle = -math.pi / 2 + i * math.pi / points;
      final point = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_TicketPainter oldDelegate) =>
      oldDelegate.paper != paper || oldDelegate.accent != accent;
}
