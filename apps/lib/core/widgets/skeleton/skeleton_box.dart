/// Komponen dasar skeleton loading.
///
/// Semua blok skeleton dibentuk dari [SkeletonBox] dan varian semantiknya
/// ([SkeletonLine], [SkeletonCircle], [SkeletonText]) sehingga:
///
/// * dimensinya mengikuti komponen asli (tinggi baris, radius kartu, ukuran
///   avatar) dan tidak menggeser tata letak saat data selesai dimuat;
/// * warna dasarnya membaca `AppTheme.skeletonBase`, yang otomatis mengikuti
///   Mode Terang/Mode Gelap;
/// * efek kilau ditambahkan sekali untuk satu kelompok oleh `AppShimmer`,
///   bukan per blok.
///
/// Blok skeleton selalu menyatakan dirinya sebagai placeholder kepada pembaca
/// layar (lihat [SkeletonBlock]) dan tidak dapat difokuskan, sehingga tidak
/// mengganggu alur aksesibilitas.
library;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'app_shimmer.dart';

/// Ukuran bersama skeleton agar konsisten dengan komponen asli aplikasi.
abstract final class SkeletonSizes {
  /// Radius kartu standar aplikasi (lihat `cardTheme` di `AppTheme`).
  static const double cardRadius = 12;

  /// Padding isi kartu standar aplikasi.
  static const double cardPadding = 16;

  /// Radius kartu sorotan (mis. `EventCard` memakai 16).
  static const double featureCardRadius = 16;

  /// Tinggi satu baris teks placeholder.
  static const double lineHeight = 12;

  /// Tinggi baris teks judul placeholder.
  static const double titleHeight = 16;

  /// Diameter avatar placeholder standar (`CircleAvatar` 40).
  static const double avatarSize = 40;

  /// Radius pill/chip placeholder.
  static const double pillRadius = 20;

  /// Jarak antar baris teks placeholder.
  static const double lineGap = 8;
}

/// Blok skeleton persegi panjang dengan sudut membulat.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = SkeletonSizes.lineHeight,
    this.radius = 8,
    this.shape = BoxShape.rectangle,
    this.color,
  });

  /// Lebar blok. `null` berarti mengikuti batas induk.
  final double? width;

  final double? height;
  final double radius;
  final BoxShape shape;

  /// Warna khusus untuk blok di atas permukaan gelap (mis. header autentikasi).
  ///
  /// `null` memakai `AppTheme.skeletonBase` yang mengikuti Mode Terang/Gelap.
  /// Di atas gradasi gelap, warna permukaan redup terlalu menyatu sehingga
  /// dipakai nada terang transparan agar tetap terbaca di kedua mode.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color ?? AppTheme.skeletonBase,
            shape: shape,
            borderRadius: shape == BoxShape.circle
                ? null
                : BorderRadius.circular(radius),
          ),
        ),
      ),
    );
  }
}

/// Placeholder satu baris teks.
///
/// [widthFactor] dipakai untuk variasi panjang baris (0–1 dari lebar induk)
/// sehingga blok teks tidak terlihat seperti satu balok rata.
class SkeletonLine extends StatelessWidget {
  const SkeletonLine({
    super.key,
    this.width,
    this.widthFactor,
    this.height = SkeletonSizes.lineHeight,
    this.radius = 6,
  }) : assert(
         width == null || widthFactor == null,
         'Gunakan width atau widthFactor, bukan keduanya.',
       );

  final double? width;
  final double? widthFactor;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final line = SkeletonBox(width: width, height: height, radius: radius);
    if (widthFactor == null) return line;
    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: line,
    );
  }
}

/// Placeholder berbentuk lingkaran (avatar, ikon, indikator).
class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, this.diameter = SkeletonSizes.avatarSize});

  final double diameter;

  @override
  Widget build(BuildContext context) =>
      SkeletonBox(width: diameter, height: diameter, shape: BoxShape.circle);
}

/// Placeholder berbentuk pill (chip, badge status, tombol kecil).
class SkeletonPill extends StatelessWidget {
  const SkeletonPill({super.key, this.width = 72, this.height = 22});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SkeletonBox(
    width: width,
    height: height,
    radius: SkeletonSizes.pillRadius,
  );
}

/// Placeholder beberapa baris teks dengan panjang yang bervariasi.
class SkeletonText extends StatelessWidget {
  const SkeletonText({
    super.key,
    this.lines = 3,
    this.lineHeight = SkeletonSizes.lineHeight,
    this.gap = SkeletonSizes.lineGap,
    this.lastLineFactor = 0.6,
    this.allLineFactors,
  });

  final int lines;
  final double lineHeight;
  final double gap;

  /// Panjang baris terakhir (fraksi lebar) agar paragraf terlihat wajar.
  final double lastLineFactor;

  /// Panjang khusus tiap baris; bila diisi, [lastLineFactor] diabaikan.
  final List<double>? allLineFactors;

  @override
  Widget build(BuildContext context) {
    final factors = allLineFactors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (var index = 0; index < lines; index++) ...<Widget>[
          if (index > 0) SizedBox(height: gap),
          SkeletonLine(
            height: lineHeight,
            widthFactor: factors != null && index < factors.length
                ? factors[index]
                : (index == lines - 1 ? lastLineFactor : 1),
          ),
        ],
      ],
    );
  }
}

/// Kerangka kartu dengan dimensi, radius, border, dan warna permukaan yang
/// sama seperti kartu asli sehingga tidak ada pergeseran tata letak.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({
    super.key,
    this.child,
    this.padding = const EdgeInsets.all(SkeletonSizes.cardPadding),
    this.margin = EdgeInsets.zero,
    this.radius = SkeletonSizes.cardRadius,
    this.width = double.infinity,
    this.height,
    this.clipBehavior = Clip.none,
  });

  final Widget? child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final double width;
  final double? height;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppTheme.border),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Membungkus satu kelompok skeleton.
///
/// Bertanggung jawab atas dua hal:
/// 1. menyalakan animasi shimmer untuk seluruh isi kelompok sekaligus;
/// 2. memberi tahu pembaca layar bahwa area ini sedang memuat, lalu
///    menyembunyikan blok dekoratif di dalamnya.
///
/// [announce] sebaiknya `false` untuk kelompok skeleton kedua dan berikutnya
/// pada halaman yang sama, agar pembaca layar tidak mengulang pengumuman.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    required this.child,
    this.label = 'Memuat konten',
    this.announce = true,
    this.animate = true,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final String label;
  final bool announce;
  final bool animate;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);

    if (!announce) {
      return ExcludeSemantics(
        child: AppShimmer(enabled: animate, child: content),
      );
    }

    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: AppShimmer(enabled: animate, child: content),
      ),
    );
  }
}
