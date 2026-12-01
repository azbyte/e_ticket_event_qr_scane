/// Token permukaan (surface) bersama halaman Admin.
///
/// Nilainya sengaja identik dengan permukaan halaman Organizer (putih, radius
/// 16 dp, shadow lembut dua lapis) agar kedua peran memakai bahasa visual yang
/// sama: kartu putih di atas kanvas hangat tanpa garis tepi.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class AdminSurface {
  AdminSurface._();

  /// Radius sudut permukaan kartu halaman Admin.
  static const double cardRadius = 16;

  /// Jarak tepi horizontal mengikuti lebar layar (ponsel 16 dp, lebih lebar 24).
  static double gutterFor(double width) => width >= 600 ? 24 : 16;

  /// Shadow lembut kartu: bayangan lebar untuk kedalaman + sentuhan terracotta
  /// tipis agar kartu terasa hangat di atas kanvas.
  static final List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: AppTheme.offBlack.withValues(alpha: 0.06),
      blurRadius: 18,
      offset: const Offset(0, 7),
    ),
    BoxShadow(
      color: AppTheme.primaryColor.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  /// Dekorasi permukaan kartu standar halaman Admin.
  static BoxDecoration cardDecoration({
    Color color = AppTheme.pureWhite,
    BorderRadius? borderRadius,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: borderRadius ?? BorderRadius.circular(cardRadius),
      boxShadow: cardShadow,
    );
  }
}
