/// Header (AppBar) bersama seluruh halaman Organizer.
///
/// Satu definisi tinggi toolbar, tipografi, warna, dan posisi aksi dipakai oleh
/// Dashboard, Scan QR, Profil, maupun halaman turunan (Event Saya, detail
/// event, Tim & Staf, Paket, Bantuan). Dengan begitu posisi ikon notifikasi
/// **identik** di semua halaman dan tidak lagi bergantung pada flag halaman.
///
/// - Tab utama memakai tampilan header Dashboard: wordmark `E Ticket.` di kiri,
///   latar transparan menyatu dengan dekorasi halaman, tanpa garis pemisah.
/// - Halaman turunan memakai judul halaman + tombol kembali seperti biasa.
///
/// [toolbarHeight] sengaja satu nilai (60 dp) untuk kedua mode: posisi vertikal
/// wordmark, judul, tombol kembali, dan ikon notifikasi konsisten.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_wordmark.dart';
import 'organizer_notification_bell.dart';

class OrganizerAppBar extends StatelessWidget implements PreferredSizeWidget {
  const OrganizerAppBar({
    super.key,
    required this.title,
    this.brandHeader = false,
    this.transparent = false,
    this.actions,
  });

  /// Tinggi toolbar untuk seluruh halaman Organizer.
  static const double toolbarHeight = 60;

  /// Judul halaman; tidak ditampilkan bila [brandHeader] aktif.
  final String title;

  /// Menampilkan wordmark `E Ticket.` sebagai identitas (tab utama).
  final bool brandHeader;

  /// `true` bila AppBar menumpang di atas dekorasi halaman
  /// ([OrganizerShell.background]) sehingga latar dan garis pemisahnya dilepas.
  final bool transparent;

  /// Aksi tambahan sebelum ikon notifikasi.
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: toolbarHeight,
      centerTitle: brandHeader ? false : null,
      titleSpacing: brandHeader ? 20 : null,
      title: brandHeader
          ? const BrandWordmark(
              key: Key('organizer-brand-wordmark'),
              fontSize: AppTheme.fontSizePageTitle,
            )
          : Text(
              title,
              style: const TextStyle(
                color: AppTheme.offBlack,
                fontWeight: FontWeight.w600,
                fontSize: AppTheme.fontSizePageTitle,
              ),
            ),
      // Tanpa `flexibleSpace` bergradasi: seluruh warna/ornamen latar berasal
      // dari satu painter halaman di belakang Scaffold, sehingga tidak ada
      // sambungan yang terlihat di bawah AppBar.
      backgroundColor: transparent
          ? Colors.transparent
          : brandHeader
          ? AppTheme.warmCanvas
          : AppTheme.pureWhite,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      // Tema global memberi garis bawah 1 dp pada setiap AppBar. Header yang
      // menyatu dengan kanvas menimpanya agar tidak ada garis yang memisahkan
      // header dari isi halaman di bawahnya.
      shape: transparent ? const Border() : null,
      iconTheme: const IconThemeData(color: AppTheme.offBlack),
      bottom: transparent
          ? null
          : const PreferredSize(
              preferredSize: Size.fromHeight(1.0),
              child: Divider(
                height: 1.0,
                thickness: 1.0,
                color: AppTheme.subtleGray,
              ),
            ),
      actions: <Widget>[
        ...?actions,
        const OrganizerNotificationBell(),
        const SizedBox(width: 12),
      ],
    );
  }
}
