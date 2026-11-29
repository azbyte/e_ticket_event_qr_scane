/// Tata letak responsif bersama untuk alur publik: halaman event, formulir
/// pendaftaran, konfirmasi data, pembayaran, dan pemberitahuan hasil.
///
/// Modul ini hanya mengatur **lebar, jarak, dan susunan** elemen. Warna,
/// tipografi, dan bentuk komponen tetap mengikuti [AppTheme] sehingga identitas
/// visual aplikasi tidak berubah. Dipakai agar setiap layar pada alur publik
/// punya batas lebar, jarak tepi, dan ukuran tombol yang konsisten di ponsel
/// maupun desktop.
library;

import 'package:flutter/material.dart';

/// Nilai ambang dan ukuran yang dipakai bersama layar alur publik.
class ResponsiveLayout {
  ResponsiveLayout._();

  /// Lebar maksimum kolom konten.
  ///
  /// Di layar lebar konten dipusatkan pada lebar ini sehingga baris teks tidak
  /// melebar penuh (sulit dibaca) dan halaman tidak terasa kosong.
  static const double maxContentWidth = 760;

  /// Di bawah lebar ini tata letak memakai susunan mobile (satu kolom).
  static const double compactBreakpoint = 600;

  /// Lebar maksimum tombol aksi utama di layar lebar.
  ///
  /// Tanpa batas ini tombol memenuhi kolom 760 dp sehingga terlihat terlalu
  /// panjang; di ponsel tombol tetap memenuhi lebar layar agar mudah disentuh.
  static const double actionMaxWidth = 420;

  /// True bila lebar layar termasuk kategori ponsel/jendela sempit.
  static bool isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < compactBreakpoint;

  /// Jarak tepi halaman yang mengikuti lebar layar (16 → 20 → 24 dp).
  static EdgeInsets pagePadding(BuildContext context, {double bottom = 32}) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width < 380
        ? 16.0
        : width < compactBreakpoint
        ? 20.0
        : 24.0;
    return EdgeInsets.fromLTRB(horizontal, 16, horizontal, bottom);
  }

  /// Jarak aman tambahan saat keyboard tampil agar isian terakhir tetap
  /// terjangkau tanpa menutupi tombol.
  static double keyboardInset(BuildContext context) =>
      MediaQuery.viewInsetsOf(context).bottom;
}

/// Membatasi dan memusatkan konten pada [ResponsiveLayout.maxContentWidth].
///
/// Dipakai sebagai pembungkus `ListView`/`SingleChildScrollView` sehingga
/// susunan halaman tetap sama seperti sebelumnya, hanya lebarnya dibatasi.
class ResponsivePage extends StatelessWidget {
  const ResponsivePage({
    super.key,
    required this.child,
    this.maxWidth = ResponsiveLayout.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// Susunan kolom aksi (tombol) yang menyesuaikan ukuran layar.
///
/// - Mobile: tombol memenuhi lebar konten sehingga mudah disentuh.
/// - Desktop: kolom dibatasi [maxWidth] dan dipusatkan agar tombol tidak
///   memanjang mengikuti lebar kartu.
class ResponsiveActions extends StatelessWidget {
  const ResponsiveActions({
    super.key,
    required this.children,
    this.maxWidth = ResponsiveLayout.actionMaxWidth,
    this.spacing = 12,
  });

  final List<Widget> children;
  final double maxWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final compact = ResponsiveLayout.isCompact(context);
    final rows = <Widget>[];
    for (var index = 0; index < children.length; index++) {
      if (index > 0) rows.add(SizedBox(height: spacing));
      rows.add(children[index]);
    }
    return Align(
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: compact ? double.infinity : maxWidth,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        ),
      ),
    );
  }
}
