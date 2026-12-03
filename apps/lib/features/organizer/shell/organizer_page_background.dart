/// Dekorasi latar bersama halaman utama Organizer (Dashboard, Scan QR, Profil).
///
/// Ketiga tab memakai **satu** dekorasi latar yang sama agar identitas visual
/// halaman terasa berasal dari aplikasi yang sama: kanvas off-white hangat
/// ([AppTheme.warmCanvas]) dengan glow peach kanan-atas dan glow hangat
/// kiri-bawah.
///
/// Dekorasi dipasang **di belakang** `Scaffold` (lihat
/// `OrganizerShell.background`) sehingga glow di belakang wordmark dan ikon
/// notifikasi menyambung langsung ke area banner dan konten â€” tidak ada bidang
/// background terpisah yang terpotong pada batas AppBar.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_page_background.dart';

class OrganizerPageBackground extends StatelessWidget {
  const OrganizerPageBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: CustomPaint(
        painter: OrganizerPageBackgroundPainter(
          palette: AppTheme.activePalette,
        ),
      ),
    );
  }
}

/// Ornamen latar halaman Organizer.
///
/// Gambar ornamennya berasal dari painter bersama [AppPageBackgroundPainter]
/// sehingga peran Admin memakai kanvas yang sama persis (kanvas off-white hangat
/// #FEFBFA, glow peach kanan-atas yang menyambung AppBar, glow hangat kiri-bawah,
/// dan dua lingkaran samar). Kelas ini dipertahankan sebagai tipe khusus halaman
/// Organizer dan tidak mengubah hasil gambar apa pun.
class OrganizerPageBackgroundPainter extends AppPageBackgroundPainter {
  const OrganizerPageBackgroundPainter({required super.palette});
}
