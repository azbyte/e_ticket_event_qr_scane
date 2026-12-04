/// Kerangka halaman Organizer (FR-66).
///
/// Menyediakan header bersama ([OrganizerAppBar]) serta navigasi utama yang
/// konsisten:
/// - Mobile: [NavigationBar] dengan tepat tiga tujuan (Dashboard, Scan QR,
///   Profil), dibingkai bentuk lengkung di tepi atas. Navigasi mobile hanya
///   menampilkan **ikon tanpa label teks**; menu aktif ditandai indikator
///   stadium berwarna utama serta ikon yang lebih besar. Nama menu tetap
///   tersedia sebagai tooltip dan label aksesibilitas.
/// - Web/desktop: sidebar dengan tiga tujuan yang sama.
///
/// Header seluruh halaman memakai tinggi toolbar dan susunan aksi yang sama
/// ([OrganizerAppBar.toolbarHeight]), sehingga posisi ikon notifikasi identik
/// di Dashboard, Scan QR, dan Profil. Tab utama memakai tampilan header
/// Dashboard (wordmark `E Ticket.`), sedangkan halaman turunan memakai judul
/// halaman + tombol kembali.
///
/// AppBar dan bottom navigation selalu berada pada posisi tetap; saat berpindah
/// tab hanya isi halaman yang memudar masuk (lihat [_TabContentTransition])
/// sehingga bidang hitam navigasi tidak ikut bergeser.
///
/// Drawer (ikon hamburger) dan avatar profil pada AppBar tidak disediakan agar
/// header tetap ringkas dan tidak ada dua pintu masuk menuju halaman yang sama.
/// Halaman turunan (Event Saya, detail event, Tim & Staf, Paket, Bantuan)
/// dibuka dari halaman yang relevan sehingga bottom navigation tidak muncul dan
/// pengguna kembali melalui tombol kembali pada AppBar.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/navigation/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../routes/app_routes.dart';
import 'organizer_app_bar.dart';

/// Satu tujuan navigasi utama Organizer.
class _OrganizerDestination {
  const _OrganizerDestination({
    required this.route,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final String route;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class OrganizerShell extends StatelessWidget {
  const OrganizerShell({
    super.key,
    required this.currentRoute,
    required this.child,
    this.title = 'Dashboard',
    this.actions,
    this.floatingActionButton,
    this.brandHeader = false,
    this.backgroundColor,
    this.background,
  });

  final String currentRoute;
  final Widget child;
  final String title;

  /// Aksi tambahan AppBar, ditampilkan sebelum ikon notifikasi.
  final List<Widget>? actions;
  final Widget? floatingActionButton;

  /// Menampilkan wordmark `E Ticket.` di kiri AppBar alih-alih judul halaman.
  ///
  /// Dipakai seluruh tab utama (Dashboard, Scan QR, Profil) agar identitas
  /// aplikasi menyatu dengan kanvas dan header terasa sama di semua tab.
  final bool brandHeader;

  /// Warna latar halaman; default mengikuti permukaan aplikasi.
  final Color? backgroundColor;

  /// Dekorasi latar satu kesatuan untuk seluruh halaman.
  ///
  /// Digambar **di belakang Scaffold** (termasuk di belakang AppBar) sehingga
  /// gradasi/ornamen halaman tidak terpotong pada batas AppBar dan tidak
  /// terlihat sebagai bidang background terpisah. AppBar otomatis dibuat
  /// transparan saat dekorasi ini diberikan.
  final Widget? background;

  /// Tepat tiga menu utama. Fitur lain (Event Saya, Tim & Staf, Paket,
  /// Bantuan) dibuka dari halaman yang relevan, bukan dari bottom navigation.
  static const List<_OrganizerDestination> _destinations =
      <_OrganizerDestination>[
        _OrganizerDestination(
          route: AppRoutes.organizerDashboard,
          icon: Icons.dashboard_outlined,
          selectedIcon: Icons.dashboard,
          label: 'Dashboard',
        ),
        _OrganizerDestination(
          route: AppRoutes.organizerScan,
          icon: Icons.qr_code_scanner_outlined,
          selectedIcon: Icons.qr_code_scanner,
          label: 'Scan QR',
        ),
        _OrganizerDestination(
          route: AppRoutes.organizerProfile,
          icon: Icons.person_outline,
          selectedIcon: Icons.person,
          label: 'Profil',
        ),
      ];

  static const double _desktopBreakpoint = 900;

  /// Indeks tab aktif; `null` bila halaman ini bukan salah satu tab utama.
  int? get _selectedIndex {
    final index = _destinations.indexWhere(
      (destination) => destination.route == currentRoute,
    );
    return index < 0 ? null : index;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= _desktopBreakpoint;
    final selectedIndex = _selectedIndex;
    // Latar halaman tunggal: AppBar dan isi halaman memakai bidang yang sama.
    final hasPageBackground = background != null;

    final scaffold = Scaffold(
      backgroundColor: hasPageBackground
          ? Colors.transparent
          : backgroundColor ?? AppTheme.surfaceColor,
      // Header bersama: satu definisi tinggi toolbar (60 dp) dan susunan aksi
      // untuk seluruh halaman, sehingga posisi ikon notifikasi tidak lagi
      // berbeda antara Dashboard, Scan QR, dan Profil.
      appBar: OrganizerAppBar(
        title: title,
        brandHeader: brandHeader,
        transparent: hasPageBackground,
        actions: actions,
      ),
      body: Row(
        children: <Widget>[
          if (isDesktop) _buildSidebar(context, selectedIndex),
          Expanded(
            // Hanya *isi halaman* yang dianimasikan saat berpindah tab. AppBar
            // dan bottom navigation berada di luar animasi ini sehingga bidang
            // hitam navigasi tidak ikut bergeser, membesar, mengecil, atau
            // memudar (penyebab efek bergetar saat transisi).
            child: selectedIndex == null
                ? child
                : _TabContentTransition(child: child),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop || selectedIndex == null
          ? null
          : _buildBottomNav(context, selectedIndex),
      floatingActionButton: floatingActionButton,
    );

    if (!hasPageBackground) return scaffold;
    // Dekorasi latar menutupi seluruh layar (termasuk area AppBar) dan tidak
    // menangkap sentuhan, sehingga AppBar, banner, dan konten terbaca sebagai
    // satu bidang.
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        IgnorePointer(child: background!),
        scaffold,
      ],
    );
  }

  /// Latar bottom navigation (identitas gelap aplikasi).
  static Color get _navBackground => AppTheme.brandInk;

  /// Tinggi area menu; safe area bawah ditangani `NavigationBar` sendiri.
  ///
  /// Navigasi hanya menampilkan ikon (tanpa label), sehingga 64 dp cukup untuk
  /// indikator stadium 56 × 32 dp beserta padding atas/bawahnya. Ikon berada di
  /// tengah area karena `NavigationBar` menyusun indikator + ikon secara
  /// terpusat ketika label disembunyikan.
  static const double _navHeight = 64;

  /// Ukuran ikon menu, dibedakan antara state aktif dan tidak aktif agar menu
  /// aktif tetap terbaca tanpa label.
  static const double _navIconSize = 26;

  /// Ukuran ikon menu aktif; sedikit lebih besar untuk menegaskan fokus.
  static const double _navSelectedIconSize = 28;

  /// Radius sudut atas kiri/kanan area navigasi (lengkung sesuai referensi).
  static const double _navCornerRadius = 20;

  Widget _buildBottomNav(BuildContext context, int selectedIndex) {
    // Bentuk lengkung dibuat lewat [ClipPath] (bukan border-radius kotak):
    // tepi atas datar dengan sudut kiri/kanan melengkung besar, sesuai
    // referensi. NavigationBar tetap dipakai apa adanya agar indikator,
    // tooltip, dan perilaku navigasi tidak berubah; hanya label teks yang
    // disembunyikan (lihat `labelBehavior`).
    return ClipPath(
      clipper: const _CurvedTopNavClipper(cornerRadius: _navCornerRadius),
      child: ColoredBox(
        color: _navBackground,
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
            elevation: 0,
            indicatorColor: AppTheme.primaryColor,
            indicatorShape: const StadiumBorder(),
            iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
              if (states.contains(WidgetState.selected)) {
                return IconThemeData(
                  color: AppTheme.onBrand,
                  size: _navSelectedIconSize,
                );
              }
              return IconThemeData(color: AppTheme.ashGray, size: _navIconSize);
            }),
            // Label tidak pernah ditampilkan; ikon memenuhi area tujuan.
            labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            height: _navHeight,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            indicatorColor: AppTheme.primaryColor,
            // Hanya ikon yang tampil: tanpa teks di bawah ikon.
            labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
            onDestinationSelected: (index) =>
                _openDestination(context, _destinations[index].route),
            destinations: _destinations
                .map(
                  (destination) => NavigationDestination(
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selectedIcon),
                    // `label` wajib diisi oleh API namun tidak dirender karena
                    // `labelBehavior` selalu menyembunyikannya. Nilai ini juga
                    // menjadi tooltip/accessibility label resmi widget, jadi
                    // tidak boleh dihapus.
                    label: destination.label,
                    tooltip: destination.label,
                  ),
                )
                .toList(growable: false),
          ),
        ),
      ),
    );
  }

  Widget _buildSidebar(BuildContext context, int? selectedIndex) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      child: Container(
        width: 248,
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: colorScheme.outlineVariant)),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.confirmation_number_outlined,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Portal Penyelenggara',
                        style: Theme.of(context).textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              for (var index = 0; index < _destinations.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _buildSidebarItem(
                    context,
                    _destinations[index],
                    selectedIndex == index,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarItem(
    BuildContext context,
    _OrganizerDestination destination,
    bool isSelected,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      selected: isSelected,
      selectedTileColor: colorScheme.primaryContainer.withValues(alpha: 0.6),
      leading: Icon(
        isSelected ? destination.selectedIcon : destination.icon,
        color: isSelected ? colorScheme.primary : AppTheme.slateGray,
      ),
      title: Text(
        destination.label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected ? colorScheme.primary : AppTheme.offBlack,
        ),
      ),
      onTap: () => _openDestination(context, destination.route),
    );
  }

  /// Berpindah tab tanpa menumpuk halaman pada stack navigasi.
  void _openDestination(BuildContext context, String route) {
    if (route == currentRoute) return;
    Navigator.pushReplacementNamed(context, route);
  }
}

/// Animasi masuk isi halaman saat berpindah tab.
///
/// Hanya area isi (di bawah AppBar dan di atas bottom navigation) yang memudar
/// masuk. Bottom navigation sengaja **tidak** dibungkus animasi apa pun agar
/// bidang hitamnya tetap diam di posisi yang sama selama navigasi; yang berubah
/// hanya indikator oranye serta warna ikon menu aktif di dalamnya.
class _TabContentTransition extends StatefulWidget {
  const _TabContentTransition({required this.child});

  final Widget child;

  @override
  State<_TabContentTransition> createState() => _TabContentTransitionState();
}

class _TabContentTransitionState extends State<_TabContentTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.tabSwitch,
  )..forward();

  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: SlideTransition(
      // Geser vertikal sangat kecil (1,5 % tinggi area isi) hanya pada konten;
      // AppBar dan bottom navigation tidak ikut bergeser.
      position: Tween<Offset>(
        begin: const Offset(0, AppMotion.tabSlideOffset),
        end: Offset.zero,
      ).animate(_opacity),
      child: widget.child,
    ),
  );
}

/// Pemotong bentuk bottom navigation.
///
/// Sesuai referensi desain: tepi atas **datar** dan hanya sudut kiri/kanan atas
/// yang melengkung besar, sehingga area gelap menyatu dengan halaman tanpa
/// membuat tonjolan di tengah. Bagian bawah tetap persegi agar menempel penuh
/// ke tepi layar.
class _CurvedTopNavClipper extends CustomClipper<Path> {
  const _CurvedTopNavClipper({required this.cornerRadius});

  /// Radius sudut atas kiri/kanan.
  final double cornerRadius;

  @override
  Path getClip(Size size) {
    final double w = size.width;
    final double h = size.height;
    // Radius tidak boleh melebihi setengah lebar/tinggi (layar sangat sempit).
    final double r = math.min(cornerRadius, math.min(w / 2, h / 2));
    return Path()
      ..moveTo(0, h)
      ..lineTo(0, r)
      // Sudut atas kiri melengkung.
      ..quadraticBezierTo(0, 0, r, 0)
      // Tepi atas datar.
      ..lineTo(w - r, 0)
      // Sudut atas kanan melengkung.
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h)
      ..close();
  }

  @override
  bool shouldReclip(_CurvedTopNavClipper oldClipper) =>
      oldClipper.cornerRadius != cornerRadius;
}
