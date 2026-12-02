/// Kerangka halaman Admin.
///
/// Menyediakan header bersama ([AdminAppBar]) serta navigasi utama yang sama
/// bentuknya dengan halaman Organizer:
/// - Mobile: [NavigationBar] gelap dengan sudut atas melengkung.
/// - Web/desktop: sidebar putih selebar 248 dp.
///
/// Halaman utama Admin (Dashboard, Moderasi, Akun, Bantuan, Profil) memakai
/// kerangka ini dengan [selectedIndex] + [onTabSelected] sehingga navigasi
/// tampil. Halaman turunan yang dibuka dari halaman lain tidak mengirim kedua
/// parameter tersebut: navigasi tidak tampil dan pengguna kembali lewat tombol
/// kembali pada AppBar (perilaku yang sama dengan halaman turunan Organizer).
///
/// Latar halaman memakai satu dekorasi ([AdminPageBackground]) yang dipasang di
/// belakang Scaffold sehingga AppBar dan isi halaman terbaca sebagai satu bidang.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'admin_app_bar.dart';
import 'admin_page_background.dart';

/// Satu tujuan navigasi utama Admin.
class _AdminDestination {
  const _AdminDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class AdminShell extends StatelessWidget {
  const AdminShell({
    super.key,
    required this.child,
    this.brandHeader = false,
    this.title,
    this.selectedIndex,
    this.onTabSelected,
    this.tabCount,
    this.actions,
    this.bottom,
    this.floatingActionButton,
  });

  final Widget child;

  /// Menampilkan wordmark `E Ticket.` di kiri AppBar Dashboard.
  final bool brandHeader;

  /// Judul halaman, ditampilkan di kiri AppBar selain Dashboard.
  final String? title;

  /// Indeks tab aktif; `null` bila halaman ini bukan halaman ber-navigasi.
  final int? selectedIndex;

  /// Callback perpindahan tab; wajib diisi agar navigasi tampil.
  final ValueChanged<int>? onTabSelected;

  /// Jumlah tujuan navigasi yang ditampilkan (mengikuti jumlah halaman).
  final int? tabCount;

  /// Aksi tambahan AppBar, ditampilkan sebelum jarak tepi kanan.
  final List<Widget>? actions;

  /// Elemen di bawah toolbar (mis. `TabBar`).
  final PreferredSizeWidget? bottom;

  final Widget? floatingActionButton;

  /// Ambang lebar untuk tata letak sidebar (sama dengan halaman Organizer).
  static const double _desktopBreakpoint = 900;

  /// Menu utama Admin; urutan dan ikon tidak berubah dari navigasi sebelumnya.
  static const List<_AdminDestination> _destinations = <_AdminDestination>[
    _AdminDestination(
      icon: Icons.admin_panel_settings_outlined,
      selectedIcon: Icons.admin_panel_settings,
      label: 'Dashboard',
    ),
    _AdminDestination(
      icon: Icons.approval_outlined,
      selectedIcon: Icons.approval,
      label: 'Moderasi',
    ),
    _AdminDestination(
      icon: Icons.manage_accounts_outlined,
      selectedIcon: Icons.manage_accounts,
      label: 'Akun',
    ),
    _AdminDestination(
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent,
      label: 'Bantuan',
    ),
    _AdminDestination(
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      label: 'Profil',
    ),
  ];

  /// Latar bottom navigation (identitas gelap aplikasi).
  static const Color _navBackground = Color(0xFF1D1C1C);

  /// Tinggi area menu; proporsi sama dengan bottom navigation Organizer.
  static const double _navHeight = 66;

  /// Radius sudut atas area navigasi.
  static const double _navCornerRadius = 20;

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= _desktopBreakpoint;
    final showNav = selectedIndex != null && onTabSelected != null;
    final destinationCount = (tabCount ?? _destinations.length).clamp(
      0,
      _destinations.length,
    );
    final visibleIndex = selectedIndex?.clamp(
      0,
      destinationCount == 0 ? 0 : destinationCount - 1,
    );

    final scaffold = Scaffold(
      // Latar transparan: kanvas dan ornamen berasal dari painter di belakang
      // Scaffold sehingga AppBar menyatu tanpa sambungan.
      backgroundColor: Colors.transparent,
      appBar: AdminAppBar(
        brandHeader: brandHeader,
        title: title,
        actions: actions,
        bottom: bottom,
      ),
      body: Row(
        children: <Widget>[
          if (isDesktop && showNav) _buildSidebar(context, visibleIndex!),
          Expanded(child: child),
        ],
      ),
      bottomNavigationBar: !isDesktop && showNav
          ? _buildBottomNav(context, visibleIndex!, destinationCount)
          : null,
      floatingActionButton: floatingActionButton,
    );

    // Dekorasi latar menutupi seluruh layar (termasuk area AppBar) dan tidak
    // menangkap sentuhan.
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const IgnorePointer(child: AdminPageBackground()),
        scaffold,
      ],
    );
  }

  Widget _buildBottomNav(
    BuildContext context,
    int selectedIndex,
    int destinationCount,
  ) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(_navCornerRadius),
      ),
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
                return const IconThemeData(color: AppTheme.pureWhite, size: 26);
              }
              return const IconThemeData(color: AppTheme.ashGray, size: 26);
            }),
            labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
              states,
            ) {
              if (states.contains(WidgetState.selected)) {
                return const TextStyle(
                  color: AppTheme.pureWhite,
                  fontSize: AppTheme.fontSizeLabel,
                  fontWeight: FontWeight.w600,
                );
              }
              return const TextStyle(
                color: AppTheme.ashGray,
                fontSize: AppTheme.fontSizeLabel,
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
            onDestinationSelected: onTabSelected,
            destinations: _destinations
                .take(destinationCount)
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

  Widget _buildSidebar(BuildContext context, int selectedIndex) {
    return Material(
      color: AppTheme.pureWhite,
      child: Container(
        width: 248,
        decoration: const BoxDecoration(
          border: Border(right: BorderSide(color: AppTheme.subtleGray)),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.confirmation_number_outlined,
                      color: AppTheme.primaryColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Portal Admin',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.offBlack,
                        ),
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
                    index,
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
    _AdminDestination destination,
    int index,
    bool isSelected,
  ) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      selected: isSelected,
      selectedTileColor: AppTheme.primaryColor.withValues(alpha: 0.08),
      leading: Icon(
        isSelected ? destination.selectedIcon : destination.icon,
        color: isSelected ? AppTheme.primaryColor : AppTheme.slateGray,
      ),
      title: Text(
        destination.label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected ? AppTheme.primaryColor : AppTheme.offBlack,
        ),
      ),
      onTap: () => onTabSelected?.call(index),
    );
  }
}
