/// Admin platform tab navigation controller (PRD section 6.1, 7.6).
///
/// Seamless navigation between Admin Overview Dashboard, Event Moderation & Global Events,
/// Account Management, Support Center, and Admin Profile.
library;

import 'package:flutter/material.dart';

import '../../../core/navigation/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/report_provider.dart';
import '../../../services/organizer_events/organizer_event_repository.dart';
import '../screens/account_management_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/admin_profile_screen.dart';
import '../screens/event_moderation_screen.dart';
import '../screens/report_management_screen.dart';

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
      const AdminDashboardScreen(),
      EventModerationScreen(repository: widget.eventRepository),
      const AccountManagementScreen(),
      ReportManagementScreen(reportProvider: _reportProvider),
      const AdminProfileScreen(),
    ];

    final screens = widget.customScreens ?? defaultScreens;
    final visibleIndex = _currentIndex < screens.length ? _currentIndex : 0;

    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      body: FadeTransition(
        opacity: _tabFade,
        child: IndexedStack(
          index: visibleIndex,
          children: screens,
        ),
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: AppTheme.secondaryColor,
          surfaceTintColor: Colors.transparent,
          indicatorColor: AppTheme.primaryColor,
          iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
            if (states.contains(WidgetState.selected)) {
              return const IconThemeData(color: AppTheme.pureWhite);
            }
            return const IconThemeData(color: AppTheme.ashGray);
          }),
          labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
            if (states.contains(WidgetState.selected)) {
              return const TextStyle(
                color: AppTheme.pureWhite,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              );
            }
            return const TextStyle(
              color: AppTheme.ashGray,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            );
          }),
        ),
        child: NavigationBar(
          selectedIndex: visibleIndex,
          backgroundColor: AppTheme.secondaryColor,
          indicatorColor: AppTheme.primaryColor,
          onDestinationSelected: (idx) => _selectTab(idx, screens.length),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: Icon(Icons.admin_panel_settings),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.approval_outlined),
              selectedIcon: Icon(Icons.approval),
              label: 'Moderasi',
            ),
            NavigationDestination(
              icon: Icon(Icons.manage_accounts_outlined),
              selectedIcon: Icon(Icons.manage_accounts),
              label: 'Akun',
            ),
            NavigationDestination(
              icon: Icon(Icons.support_agent_outlined),
              selectedIcon: Icon(Icons.support_agent),
              label: 'Support',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profil',
            ),
          ].take(screens.length).toList(),
        ),
      ),
    );
  }
}
