/// Token permukaan (surface) bersama halaman Organizer.
///
/// Dashboard, Scan QR, dan Profil memakai satu definisi permukaan kartu agar
/// warna, radius, dan shadow konsisten: permukaan putih di atas kanvas hangat,
/// sudut membulat 16 dp, dan shadow lembut dua lapis tanpa garis tepi.
///
/// Nilainya identik dengan kartu acara Dashboard yang sudah disetujui, sehingga
/// memakai token ini **tidak mengubah** tampilan kartu tersebut — hanya
/// menyatukan sumber definisinya.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class OrganizerSurface {
  OrganizerSurface._();

  /// Radius sudut permukaan kartu halaman Organizer.
  static const double cardRadius = 16;

  /// Jarak tepi horizontal mengikuti lebar layar (ponsel 16 dp, lebih lebar 24).
  ///
  /// Dipakai bersama oleh Dashboard, Scan QR, dan Profil agar margin konten
  /// terasa sama pada semua ukuran layar.
  static double gutterFor(double width) => width >= 600 ? 24 : 16;

  /// Shadow lembut kartu: bayangan lebar untuk kedalaman + sentuhan terracotta
  /// tipis agar kartu terasa hangat di atas kanvas.
  static List<BoxShadow> get cardShadow => <BoxShadow>[
    BoxShadow(
      color: AppTheme.shadowBase.withValues(alpha: 0.06),
      blurRadius: 18,
      offset: const Offset(0, 7),
    ),
    BoxShadow(
      color: AppTheme.primaryColor.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  /// Dekorasi permukaan kartu standar halaman Organizer.
  static BoxDecoration cardDecoration({
    Color? color,
    BorderRadius? borderRadius,
  }) {
    return BoxDecoration(
      color: color ?? AppTheme.pureWhite,
      borderRadius: borderRadius ?? BorderRadius.circular(cardRadius),
      boxShadow: cardShadow,
    );
  }
}
