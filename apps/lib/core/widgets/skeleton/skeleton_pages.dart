/// Tata letak skeleton tingkat halaman yang dipakai berulang.
///
/// Layar yang isinya berupa daftar kartu (event, tiket, pesanan, notifikasi,
/// peserta, admin) memakai [SkeletonListLayout] agar padding tepi, jarak antar
/// item, dan jumlah placeholder konsisten. Bentuk header yang khas satu layar
/// tetap disusun pada layar tersebut dari primitif `skeleton_box.dart`.
library;

import 'package:flutter/material.dart';

/// Daftar skeleton dengan padding dan jarak yang sama seperti daftar asli.
class SkeletonListLayout extends StatelessWidget {
  const SkeletonListLayout({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = const EdgeInsets.all(16),
    this.spacing = 12,
    this.physics = const NeverScrollableScrollPhysics(),
    this.shrinkWrap = true,
  });

  final int itemCount;
  final WidgetBuilder itemBuilder;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final ScrollPhysics? physics;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: padding,
      physics: physics,
      shrinkWrap: shrinkWrap,
      itemCount: itemCount,
      separatorBuilder: (_, _) => SizedBox(height: spacing),
      itemBuilder: (context, _) => itemBuilder(context),
    );
  }
}
