/// Wordmark identitas aplikasi `E Ticket.`.
///
/// Satu-satunya definisi tampilan wordmark agar header autentikasi dan AppBar
/// dashboard memakai identitas yang sama. Titik di akhir wordmark memakai aksen
/// oranye ([AppTheme.brightAccent]) sebagai ciri visual aplikasi.
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.fontSize = 22,
    this.color,
    this.dotColor,
  });

  /// Ukuran teks wordmark. Dijaga kecil di AppBar agar tidak mengalahkan
  /// informasi dashboard.
  final double fontSize;

  /// Warna teks `E Ticket` (putih pada header gelap, gelap pada AppBar).
  final Color? color;

  /// Warna titik aksen; default aksen oranye tema.
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          const TextSpan(text: 'E Ticket'),
          TextSpan(
            text: '.',
            style: TextStyle(color: dotColor ?? AppTheme.brightAccent),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color ?? AppTheme.offBlack,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.1,
      ),
    );
  }
}
