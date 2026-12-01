/// Admin platform tab navigation controller (PRD section 6.1, 7.6).
///
/// Seamless navigation between Admin Overview Dashboard, Event Moderation & Global Events,
/// Account Management, and Support Center.
library;

import 'package:flutter/material.dart';

import '../../../core/navigation/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/report_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_events/organizer_event_repository.dart';
import '../screens/account_management_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/event_moderation_screen.dart';
import '../screens/report_management_screen.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class AdminTabController extends StatefulWidget {
  const AdminTabController({
    super.key,
    this.initialIndex = 0,
    this.eventRepository,
    this.reportProvider,
    this.customScreens,
  });

  final int initialIndex;
  final OrganizerEventRepository? eventRepository;
  final ReportProvider? reportProvider;
  final List<Widget>? customScreens;

  @override
  State<AdminTabController> createState() => _AdminTabControllerState();
}

class _AdminTabControllerState extends State<AdminTabController>
    with SingleTickerProviderStateMixin {
  late int _currentIndex;
  late final ReportProvider _reportProvider;

  /// Fade singkat saat konten tab berganti.
  ///
  /// `IndexedStack` dipertahankan apa adanya sehingga state setiap tab (form,
  /// posisi scroll, data yang sudah dimuat) tidak hilang. Yang dianimasikan
  /// hanya opasitas pembungkusnya.
  late final AnimationController _tabFadeController = AnimationController(
    vsync: this,
    duration: AppMotion.indexedTabFade,
    value: 1,
  );
  late final Animation<double> _tabFade = CurvedAnimation(
    parent: _tabFadeController,
    curve: AppMotion.enter,
  );

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _reportProvider = widget.reportProvider ?? ReportProvider();
  }

  @override
  void dispose() {
    _tabFadeController.dispose();
    super.dispose();
  }

  void _selectTab(int index, int tabCount) {
    if (index >= tabCount || index == _currentIndex) return;
    setState(() => _currentIndex = index);
    // Mulai dari opasitas rendah lalu naik cepat; tidak ada rebuild tambahan
    // pada halaman tab karena hanya pembungkus yang berubah.
    _tabFadeController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final defaultScreens = <Widget>[
      const AdminDashboardScreen(embedded: true),
      EventModerationScreen(
        repository: widget.eventRepository,
        embedded: true,
      ),
      const AccountManagementScreen(embedded: true),
      ReportManagementScreen(
        reportProvider: _reportProvider,
        embedded: true,
      ),
      const _AdminBusinessHubScreen(),
    ];

    final screens = widget.customScreens ?? defaultScreens;
    final visibleIndex = _currentIndex < screens.length ? _currentIndex : 0;

    // Kerangka (AppBar bersama, sidebar/desktop, bottom navigation) identik
    // dengan halaman Organizer. Hanya isi halaman yang memudar saat tab
    // berganti, sehingga AppBar dan navigasi tetap diam.
    return AdminShell(
      brandHeader: true,
      selectedIndex: visibleIndex,
      tabCount: screens.length,
      onTabSelected: (index) => _selectTab(index, screens.length),
      child: FadeTransition(
        opacity: _tabFade,
        child: IndexedStack(index: visibleIndex, children: screens),
      ),
    );
  }
}

/// Hub modul bisnis Admin (isi tab "Bisnis").
///
/// Hanya menyusun ulang tampilan daftar modul; rute, urutan, dan aksinya tetap.
class _AdminBusinessHubScreen extends StatelessWidget {
  const _AdminBusinessHubScreen();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: ListView(
            padding: EdgeInsets.fromLTRB(gutter, 16, gutter, 32),
            children: <Widget>[
              const AdminPageHeader(
                title: 'Modul Bisnis Platform',
                subtitle:
                    'Paket layanan, langganan organizer, transaksi, '
                    'pengaturan, dan audit tindakan admin.',
              ),
              const SizedBox(height: 16),
              AdminCard(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: <Widget>[
                    _BusinessRouteTile(
                      icon: Icons.inventory_2_outlined,
                      title: 'Manajemen Paket Layanan',
                      route: AppRoutes.adminPackages,
                    ),
                    const _BusinessDivider(),
                    _BusinessRouteTile(
                      icon: Icons.card_membership_outlined,
                      title: 'Langganan Organizer',
                      route: AppRoutes.adminSubscriptions,
                    ),
                    const _BusinessDivider(),
                    _BusinessRouteTile(
                      icon: Icons.monetization_on_outlined,
                      title: 'Transaksi & Pendapatan',
                      route: AppRoutes.adminTransactions,
                    ),
                    const _BusinessDivider(),
                    _BusinessRouteTile(
                      icon: Icons.settings_outlined,
                      title: 'Pengaturan Platform',
                      route: AppRoutes.adminSettings,
                    ),
                    const _BusinessDivider(),
                    _BusinessRouteTile(
                      icon: Icons.history_outlined,
                      title: 'Audit Log',
                      route: AppRoutes.adminAuditLog,
                    ),
                    const _BusinessDivider(),
                    _BusinessRouteTile(
                      icon: Icons.person_outline,
                      title: 'Profil Administrator',
                      route: AppRoutes.adminProfile,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Garis pemisah antar item di dalam satu permukaan kartu.
class _BusinessDivider extends StatelessWidget {
  const _BusinessDivider();

  @override
  Widget build(BuildContext context) => const Divider(
    height: 1,
    thickness: 1,
    color: AppTheme.subtleGray,
    indent: 16,
    endIndent: 16,
  );
}

class _BusinessRouteTile extends StatelessWidget {
  const _BusinessRouteTile({
    required this.icon,
    required this.title,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String route;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: AppTheme.primaryColor),
    title: Text(
      title,
      style: const TextStyle(
        color: AppTheme.offBlack,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    ),
    trailing: const Icon(
      Icons.chevron_right,
      size: 20,
      color: AppTheme.slateGray,
    ),
    onTap: () => Navigator.pushNamed(context, route),
  );
}

