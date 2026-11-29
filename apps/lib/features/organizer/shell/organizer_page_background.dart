/// Dekorasi latar bersama halaman utama Organizer (Dashboard, Scan QR, Profil).
///
/// Ketiga tab memakai **satu** dekorasi latar yang sama agar identitas visual
/// halaman terasa berasal dari aplikasi yang sama: kanvas off-white hangat
/// ([AppTheme.warmCanvas]) dengan glow peach kanan-atas dan glow hangat
/// kiri-bawah.
///
/// Dekorasi dipasang **di belakang** `Scaffold` (lihat
/// `OrganizerShell.background`) sehingga glow di belakang wordmark dan ikon
/// notifikasi menyambung langsung ke area banner dan konten — tidak ada bidang
/// background terpisah yang terpotong pada batas AppBar.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class OrganizerPageBackground extends StatelessWidget {
  const OrganizerPageBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand(
      child: CustomPaint(painter: OrganizerPageBackgroundPainter()),
    );
  }
}

/// Ornamen latar halaman Organizer.
///
/// Mengikuti referensi desain: kanvas off-white hangat (#FEFBFA) dengan glow
/// peach lembut di kanan atas (menyambung AppBar) dan glow hangat di kiri bawah
/// (di belakang FAB), ditambah dua lingkaran samar sebagai ornamen dekoratif.
/// Semua elemen memakai warna [AppTheme] dengan opacity rendah sehingga terbaca
/// sebagai dekorasi, bukan objek; painter hanya menggambar dan tidak menangkap
/// sentuhan (dibungkus `IgnorePointer` oleh pemanggil).
class OrganizerPageBackgroundPainter extends CustomPainter {
  const OrganizerPageBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    if (w <= 0 || h <= 0) return;

    // 0. Kanvas hangat sebagai dasar satu-satunya bidang halaman.
    canvas.drawRect(Offset.zero & size, Paint()..color = AppTheme.warmCanvas);

    // Warna glow diturunkan dari aksen oranye tema (peach hangat), bukan
    // terracotta pekat, agar latar terbaca sebagai dekorasi lembut.
    const Color glowColor = Color(0xFFFD9A55);

    // 1. Glow peach kanan atas: pusatnya di atas tepi layar sehingga gradasi
    //    menyapu dari area wordmark/ikon notifikasi dan memudar sebelum
    //    mencapai tengah layar. Opacity rendah agar terbaca sebagai dekorasi.
    _drawGlow(
      canvas,
      center: Offset(w * 0.87, -h * 0.18),
      radius: w * 0.76,
      color: glowColor,
      opacities: const <double>[0.30, 0.24, 0.17, 0.07, 0.02, 0],
      stops: const <double>[0, 0.45, 0.58, 0.72, 0.85, 1],
    );

    // 2. Ornamen lingkaran samar kanan atas: hanya busurnya yang terlihat di
    //    area header (sebagian tertutup banner), sesuai referensi.
    _drawCircleOutline(
      canvas,
      center: Offset(w * 0.87, -h * 0.18),
      radius: w * 0.76,
      color: AppTheme.primaryColor,
      opacity: 0.04,
    );

    // 3. Glow hangat kiri bawah: sapuan peach lebar dari sudut kiri bawah ke
    //    atas, di belakang tombol Tambah Acara dan bottom navigation.
    _drawGlow(
      canvas,
      center: Offset(-w * 0.06, h * 1.02),
      radius: w * 0.72,
      radiusY: w * 0.40,
      color: glowColor,
      opacities: const <double>[0.95, 0.82, 0.70, 0.62, 0.44, 0.22, 0],
      stops: const <double>[0, 0.45, 0.62, 0.72, 0.86, 0.90, 1],
    );

    // 4. Ornamen lingkaran samar kiri bawah sebagai penyeimbang komposisi.
    _drawCircleOutline(
      canvas,
      center: Offset(-w * 0.06, h * 1.02),
      radius: w * 0.72,
      radiusY: w * 0.40,
      color: AppTheme.primaryColor,
      opacity: 0.05,
    );
  }

  /// Glow radial lembut dengan pusat dan radius tertentu.
  ///
  /// Bila [radiusY] diisi dan berbeda dari [radius], bentuknya menjadi elips
  /// (lebar mengikuti layar, pendek secara vertikal) seperti sapuan cahaya pada
  /// referensi.
  void _drawGlow(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required List<double> opacities,
    required List<double> stops,
    double? radiusY,
  }) {
    if (radius <= 0) return;
    final colors = <Color>[
      for (final opacity in opacities) color.withValues(alpha: opacity),
    ];
    final shader = RadialGradient(
      colors: colors,
      stops: stops,
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius));

    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (radiusY != null && radiusY > 0 && radiusY != radius) {
      canvas.scale(1, radiusY / radius);
    }
    canvas.drawCircle(Offset.zero, radius, Paint()..shader = shader);
    canvas.restore();
  }

  /// Tepi lingkaran (atau elips) tipis sebagai ornamen latar.
  void _drawCircleOutline(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required double opacity,
    double? radiusY,
  }) {
    if (radius <= 0) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (radiusY != null && radiusY > 0 && radiusY != radius) {
      canvas.scale(1, radiusY / radius);
    }
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color.withValues(alpha: opacity),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(OrganizerPageBackgroundPainter oldDelegate) => false;
}
