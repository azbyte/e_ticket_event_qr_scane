/// Dekorasi latar halaman Admin.
///
/// Memakai painter kanvas bersama ([AppPageBackgroundPainter]) sehingga halaman
/// Admin dan Organizer tampil di atas kanvas hangat, gradasi, dan ornamen yang
/// identik. Dekorasi dipasang di belakang `Scaffold` (lihat `AdminShell`)
/// sehingga glow di belakang wordmark dan ikon aksi menyambung dengan konten.
library;

import 'package:flutter/material.dart';

import '../../../core/widgets/app_page_background.dart';

class AdminPageBackground extends StatelessWidget {
  const AdminPageBackground({super.key});

  @override
  Widget build(BuildContext context) => const AppPageBackground();
}
