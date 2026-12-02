/// Dekorasi latar halaman bersama: kanvas off-white hangat dengan glow peach.
///
/// Satu implementasi painter dipakai bersama oleh halaman Organizer dan Admin
/// supaya seluruh area peran memakai kanvas, gradasi, dan ornamen yang identik.
/// Widget pembungkus per peran (mis. `OrganizerPageBackground`) tetap menjadi
/// pintu masuk halaman masing-masing, sehingga susunan halaman tidak berubah.
library;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_theme.dart';

class AppPageBackground extends StatelessWidget {
  const AppPageBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: CustomPaint(
        painter: AppPageBackgroundPainter(palette: AppTheme.activePalette),
      ),
    );
  }
}

/// Ornamen latar: kanvas hangat dari token tema dengan glow peach kanan-atas
/// (menyambung AppBar) dan glow hangat kiri-bawah, ditambah dua lingkaran samar
/// sebagai dekorasi.
///
/// Semua elemen memakai warna [AppTheme] dan opacity yang dikalikan
/// `glowAlphaScale` palet aktif, sehingga Dark Mode tampil sebagai kanvas gelap
/// dengan glow lembut, bukan bidang oranye yang menyilaukan.
class AppPageBackgroundPainter extends CustomPainter {
  const AppPageBackgroundPainter({required this.palette});

  /// Palet yang sedang dipakai; dipakai juga oleh [shouldRepaint] agar kanvas
  /// digambar ulang ketika tema berganti.
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    if (w <= 0 || h <= 0) return;

    final double scale = palette.glowAlphaScale;
    final Color glowColor = palette.glow;

    // 0. Kanvas sebagai dasar satu-satunya bidang halaman.
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.canvas);

    // 1. Glow peach kanan atas: pusatnya di atas tepi layar sehingga gradasi
    //    menyapu dari area wordmark/ikon notifikasi dan memudar sebelum
    //    mencapai tengah layar.
    _drawGlow(
      canvas,
      center: Offset(w * 0.87, -h * 0.18),
      radius: w * 0.76,
      color: glowColor,
      opacities: <double>[
        for (final o in const <double>[0.30, 0.24, 0.17, 0.07, 0.02, 0])
          o * scale,
      ],
      stops: const <double>[0, 0.45, 0.58, 0.72, 0.85, 1],
    );

    // 2. Ornamen lingkaran samar kanan atas: hanya busurnya yang terlihat di
    //    area header.
    _drawCircleOutline(
      canvas,
      center: Offset(w * 0.87, -h * 0.18),
      radius: w * 0.76,
      color: palette.primary,
      opacity: 0.04 * scale,
    );

    // 3. Glow hangat kiri bawah: sapuan peach lebar dari sudut kiri bawah ke
    //    atas, di belakang tombol aksi dan bottom navigation.
    _drawGlow(
      canvas,
      center: Offset(-w * 0.06, h * 1.02),
      radius: w * 0.72,
      radiusY: w * 0.40,
      color: glowColor,
      opacities: <double>[
        for (final o in const <double>[0.95, 0.82, 0.70, 0.62, 0.44, 0.22, 0])
          o * scale,
      ],
      stops: const <double>[0, 0.45, 0.62, 0.72, 0.86, 0.90, 1],
    );

    // 4. Ornamen lingkaran samar kiri bawah sebagai penyeimbang komposisi.
    _drawCircleOutline(
      canvas,
      center: Offset(-w * 0.06, h * 1.02),
      radius: w * 0.72,
      radiusY: w * 0.40,
      color: palette.primary,
      opacity: 0.05 * scale,
    );
  }

  /// Glow radial lembut dengan pusat dan radius tertentu.
  ///
  /// Bila [radiusY] diisi dan berbeda dari [radius], bentuknya menjadi elips
  /// (lebar mengikuti layar, pendek secara vertikal).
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
  bool shouldRepaint(AppPageBackgroundPainter oldDelegate) =>
      oldDelegate.palette != palette;
}
