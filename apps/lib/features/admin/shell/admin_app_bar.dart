/// Header (AppBar) bersama seluruh halaman Admin.
///
/// Satu definisi tinggi toolbar, tipografi, warna, dan posisi aksi dipakai oleh
/// seluruh halaman Admin agar posisi ikon aksi **identik** di semua halaman dan
/// tidak bergantung pada flag halaman.
///
/// - Halaman utama (Dashboard, Moderasi, Akun, Support, Bisnis) memakai wordmark
///   `E Ticket.` di kiri seperti halaman Organizer, latar transparan menyatu
///   dengan dekorasi halaman, tanpa garis pemisah.
/// - Halaman turunan memakai judul halaman + tombol kembali seperti biasa.
///
/// [toolbarHeight] satu nilai (60 dp) untuk kedua mode sehingga posisi vertikal
/// wordmark, judul, tombol kembali, dan aksi konsisten.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_wordmark.dart';

class AdminAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AdminAppBar({
    super.key,
    required this.title,
    this.brandHeader = false,
    this.actions,
    this.bottom,
  });

  /// Tinggi toolbar untuk seluruh halaman Admin.
  static const double toolbarHeight = 60;

  /// Judul halaman; tidak ditampilkan bila [brandHeader] aktif.
  final String title;

  /// Menampilkan wordmark `E Ticket.` sebagai identitas (halaman utama).
  final bool brandHeader;

  /// Aksi tambahan di kanan, ditampilkan sebelum jarak tepi kanan.
  final List<Widget>? actions;

  /// Elemen di bawah toolbar (mis. `TabBar` pada halaman ber-tab).
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize => Size.fromHeight(
    toolbarHeight + (bottom?.preferredSize.height ?? 0),
  );

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: toolbarHeight,
      centerTitle: brandHeader ? false : null,
      titleSpacing: brandHeader ? 20 : null,
      title: brandHeader
          ? const BrandWordmark(
              key: Key('admin-brand-wordmark'),
              fontSize: 22,
            )
          : Text(
              title,
              style: const TextStyle(
                color: AppTheme.offBlack,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
      // Latar selalu transparan: warna/ornamen halaman berasal dari satu painter
      // di belakang Scaffold sehingga tidak ada sambungan yang terlihat di bawah
      // AppBar.
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      // Tema global memberi garis bawah 1 dp pada setiap AppBar. Header yang
      // menyatu dengan kanvas menimpanya agar tidak ada garis pemisah.
      shape: const Border(),
      iconTheme: const IconThemeData(color: AppTheme.offBlack),
      bottom: bottom,
      actions: <Widget>[
        ...?actions,
        const SizedBox(width: 12),
      ],
    );
  }
}
