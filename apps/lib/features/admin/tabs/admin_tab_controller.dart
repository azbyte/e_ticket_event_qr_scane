/// Admin platform tab navigation controller (PRD section 6.1, 7.6).
///
/// Navigasi antar-Dashboard, Moderasi, Akun, Bantuan, dan Profil Admin.
library;

import 'package:flutter/material.dart';

import '../../../app_router.dart';
import '../../../core/navigation/app_motion.dart';
import '../../../models/user/user_role.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/report_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_events/organizer_event_repository.dart';
import '../../organizer/shell/access_denied_screen.dart';
import '../screens/account_management_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/admin_profile_screen.dart';
import '../screens/event_moderation_screen.dart';
import '../screens/report_management_screen.dart';
import '../shell/admin_shell.dart';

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
    if (index < 0 || index >= tabCount || index == _currentIndex) return;
    setState(() => _currentIndex = index);
    // Mulai dari opasitas rendah lalu naik cepat; tidak ada rebuild tambahan
    // pada halaman tab karena hanya pembungkus yang berubah.
    _tabFadeController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthProvider.maybeOf(context);
    if (widget.customScreens == null &&
        auth != null &&
        !auth.isRestoringSession &&
        (!auth.isAuthenticated || auth.user?.role != UserRole.admin)) {
      return AccessDeniedScreen(
        reason: auth.isAuthenticated
            ? 'Halaman ini khusus untuk Administrator Platform.'
            : 'Silakan masuk sebagai Administrator Platform untuk mengakses portal ini.',
        returnRoute: auth.isAuthenticated
            ? AppRouter.homeRouteForRole(auth.user?.role.name)
            : AppRoutes.login,
      );
    }

    final defaultScreens = <Widget>[
      const AdminDashboardScreen(embedded: true),
      EventModerationScreen(repository: widget.eventRepository, embedded: true),
      const AccountManagementScreen(embedded: true),
      ReportManagementScreen(reportProvider: _reportProvider, embedded: true),
      const AdminProfileScreen(embedded: true),
    ];

    final screens = widget.customScreens ?? defaultScreens;
    final visibleIndex = _currentIndex >= 0 && _currentIndex < screens.length
        ? _currentIndex
        : 0;
    final title = switch (visibleIndex) {
      1 => 'Moderasi & Event Platform',
      2 => 'Pengelolaan Akun Platform',
      3 => 'Pusat Bantuan Admin',
      4 => 'Profil Administrator',
      _ => null,
    };

    // Kerangka (AppBar bersama, sidebar/desktop, bottom navigation) identik
    // dengan halaman Organizer. Hanya isi halaman yang memudar saat tab
    // berganti, sehingga AppBar dan navigasi tetap diam.
    return AdminShell(
      brandHeader: visibleIndex == 0,
      title: title,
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
