/// Kerangka halaman Organizer (FR-66).
///
/// Menyediakan AppBar ringkas (identitas `E Ticket.` pada dashboard, judul
/// halaman pada tab lain) serta navigasi utama yang konsisten:
/// - Mobile: [NavigationBar] dengan tepat tiga tujuan (Dashboard, Scan QR,
///   Profil), dibingkai bentuk lengkung di tepi atas.
/// - Web/desktop: sidebar dengan tiga tujuan yang sama.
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
import '../../../core/widgets/brand_wordmark.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_notifications/organizer_notifications_service.dart';
import '../../notifications/screens/notification_list_screen.dart';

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

  /// Menampilkan wordmark `E Ticket.` di kiri AppBar (dipakai Dashboard) alih-
  /// alih judul halaman. Identitas aplikasi jadi menyatu dengan dashboard tanpa
  /// menyerupai header halaman login.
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

  /// Tombol ikon AppBar tanpa background.
  ///
  /// Ikon tampil langsung di atas latar halaman (tanpa lingkaran putih, shadow,
  /// atau bidang tersendiri) sesuai desain header dashboard yang menyatu dengan
  /// kanvas. Area sentuh tetap 44 dp agar tetap nyaman di perangkat mobile.
  static Widget iconAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Key? key,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 22),
      style: IconButton.styleFrom(
        foregroundColor: AppTheme.offBlack,
        // Tanpa bidang background: hanya ikon di atas latar halaman.
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        minimumSize: const Size(44, 44),
        fixedSize: const Size(44, 44),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: const CircleBorder(),
      ),
    );
  }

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
          : backgroundColor ?? const Color(0xFFF6F6F6),
      appBar: AppBar(
        // Tinggi ringkas agar daftar acara tetap menjadi fokus halaman.
        // Untuk header brand, referensi memakai area ringkas tanpa divider
        // sehingga wordmark duduk dekat dengan kartu sapaan.
        toolbarHeight: brandHeader ? 44 : 60,
        centerTitle: brandHeader ? false : null,
        titleSpacing: brandHeader ? 20 : null,
        title: brandHeader
            ? const BrandWordmark(
                key: Key('dashboard-brand-wordmark'),
                fontSize: 22,
              )
            : Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF181818),
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
        // Tanpa `flexibleSpace` bergradasi: seluruh warna/ornamen latar berasal
        // dari satu painter halaman di belakang Scaffold, sehingga tidak ada
        // sambungan yang terlihat di bawah AppBar.
        backgroundColor: hasPageBackground
            ? Colors.transparent
            : brandHeader
            ? AppTheme.warmCanvas
            : const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        // Tema global memberi garis bawah 1 dp pada setiap AppBar. Header yang
        // menyatu dengan kanvas (brand `E Ticket.` dan latar halaman satu
        // bidang) menimpanya agar tidak ada garis yang memisahkan header dari
        // isi halaman di bawahnya.
        shape: hasPageBackground || brandHeader ? const Border() : null,
        iconTheme: const IconThemeData(color: Color(0xFF181818)),
        bottom: brandHeader
            ? null
            : const PreferredSize(
                preferredSize: Size.fromHeight(1.0),
                child: Divider(
                  height: 1.0,
                  thickness: 1.0,
                  color: Color(0xFFE2E2E2),
                ),
              ),
        actions: <Widget>[
          ...?actions,
          _buildNotificationAction(context),
          const SizedBox(width: 12),
        ],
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

  Widget _buildNotificationAction(BuildContext context) {
    final unreadCount = OrganizerNotificationService.instance.unreadCount;
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          iconAction(
            icon: Icons.notifications_outlined,
            tooltip: 'Notifikasi',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const NotificationListScreen(),
              ),
            ),
          ),
          if (unreadCount > 0)
            Positioned(
              top: -2,
              right: -2,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.errorColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.pureWhite, width: 1.5),
                  ),
                  child: Text(
                    unreadCount > 9 ? '9+' : '$unreadCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 10,
                      height: 1,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Latar bottom navigation (identitas gelap aplikasi).
  static const Color _navBackground = Color(0xFF1D1C1C);

  /// Tinggi area menu; safe area bawah ditangani `NavigationBar` sendiri.
  ///
  /// 66 dp memberi ruang ikon 26 + indikator + label 13 sp tanpa terpotong,
  /// dengan proporsi indikator ± 52 dp tinggi seperti referensi.
  static const double _navHeight = 66;

  /// Radius sudut atas kiri/kanan area navigasi (lengkung sesuai referensi).
  static const double _navCornerRadius = 20;

  Widget _buildBottomNav(BuildContext context, int selectedIndex) {
    // Bentuk lengkung dibuat lewat [ClipPath] (bukan border-radius kotak):
    // tepi atas datar dengan sudut kiri/kanan melengkung besar, sesuai
    // referensi. NavigationBar tetap dipakai apa adanya agar indikator, label,
    // tooltip, dan perilaku navigasi tidak berubah.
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
            indicatorColor: const Color(0xFFE9480F),
            indicatorShape: const StadiumBorder(),
            iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
              if (states.contains(WidgetState.selected)) {
                return const IconThemeData(color: Color(0xFFFFFFFF), size: 26);
              }
              return const IconThemeData(color: Color(0xFFA8A8A8), size: 26);
            }),
            labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
              states,
            ) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                );
              }
              return const TextStyle(
                color: Color(0xFFA8A8A8),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            height: _navHeight,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            indicatorColor: const Color(0xFFE9480F),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (index) =>
                _openDestination(context, _destinations[index].route),
            destinations: _destinations
                .map(
                  (destination) => NavigationDestination(
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selectedIcon),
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
                            ?.copyWith(fontWeight: FontWeight.w700),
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
        color: isSelected ? colorScheme.primary : Colors.black54,
      ),
      title: Text(
        destination.label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: isSelected ? colorScheme.primary : Colors.black87,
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
/// hanya indikator oranye serta warna ikon/label menu aktif di dalamnya.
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
