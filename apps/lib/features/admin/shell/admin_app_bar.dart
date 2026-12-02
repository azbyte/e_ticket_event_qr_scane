/// Header (AppBar) bersama seluruh halaman Admin.
///
/// Satu definisi tinggi toolbar, tipografi, warna, dan posisi aksi dipakai oleh
/// seluruh halaman Admin agar posisi ikon aksi **identik** di semua halaman dan
/// tidak bergantung pada flag halaman.
///
/// - Dashboard memakai wordmark `E Ticket.` di kiri.
/// - Halaman Admin lain menampilkan judul halaman dan aksi.
/// - Semua halaman menyediakan aksi notifikasi dengan provider bersama.
///
/// [toolbarHeight] satu nilai (60 dp) untuk kedua mode sehingga posisi vertikal
/// wordmark, tombol kembali, dan aksi konsisten.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_wordmark.dart';
import 'admin_surface.dart';
import '../../organizer/shell/organizer_app_bar.dart';
import '../../organizer/shell/organizer_notification_bell.dart';

class AdminAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AdminAppBar({
    super.key,
    this.brandHeader = false,
    this.title,
    this.actions,
    this.bottom,
  });

  /// Tinggi toolbar disamakan langsung dengan header Organizer.
  static const double toolbarHeight = OrganizerAppBar.toolbarHeight;

  /// Menampilkan wordmark `E Ticket.` sebagai identitas Dashboard.
  final bool brandHeader;

  /// Judul halaman yang ditampilkan sejajar dengan wordmark pada halaman lain.
  final String? title;

  /// Aksi tambahan di kanan, ditampilkan sebelum jarak tepi kanan.
  final List<Widget>? actions;

  /// Elemen di bawah toolbar (mis. `TabBar` pada halaman ber-tab).
  final PreferredSizeWidget? bottom;

  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final titleTopPadding =
        (brandHeader || title != null) &&
            AdminSurface.gutterFor(MediaQuery.of(context).size.width) != 16
        ? 8.0
        : 0.0;
    // Split the 14 dp gap before page controls evenly around the AppBar title.
    final titleOffset = (14 + titleTopPadding) / 2;

    return AppBar(
      toolbarHeight: toolbarHeight,
      centerTitle: brandHeader || title != null ? false : null,
      titleSpacing: brandHeader || title != null ? 20 : null,
      title: brandHeader
          ? Transform.translate(
              offset: Offset(0, titleOffset),
              child: const BrandWordmark(
                key: Key('admin-brand-wordmark'),
                fontSize: AppTheme.fontSizePageTitle,
              ),
            )
          : title == null
          ? null
          : Transform.translate(
              offset: Offset(0, titleOffset),
              child: Text(
                title!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.offBlack,
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizePageTitle,
                  letterSpacing: -0.6,
                  height: 1.1,
                ),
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
        Transform.translate(
          offset: Offset(0, titleOffset),
          child: const OrganizerNotificationBell(),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}
