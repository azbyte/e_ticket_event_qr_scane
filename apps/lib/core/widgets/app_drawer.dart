import 'package:flutter/material.dart';

import '../../features/admin/tabs/admin_tab_controller.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/events/screens/event_list_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/notifications/screens/notification_list_screen.dart';
import '../../features/orders/screens/order_list_screen.dart';
import '../../features/organizer/tabs/organizer_tab_controller.dart';
import '../../features/reports/screens/report_form_screen.dart';
import '../../features/staff/screens/staff_dashboard_screen.dart';
import '../../features/tickets/screens/ticket_list_screen.dart';
import '../theme/app_theme.dart';
import 'theme_mode_toggle.dart';

/// Navigation Drawer providing access to all 4 platform roles and core features.
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  void _navigateTo(BuildContext context, Widget screen) {
    Navigator.of(context).pop(); // close drawer
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppTheme.pureWhite,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: AppTheme.offBlack,
              border: Border(
                bottom: BorderSide(color: AppTheme.primaryColor, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppTheme.primaryColor,
                  child: Icon(
                    Icons.qr_code_scanner,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'E-Ticket QR Scanner',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: AppTheme.fontSizeCardHeading,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Platform Manajemen & Tiket Acara',
                  style: TextStyle(
                    color: AppTheme.ashGray,
                    fontSize: AppTheme.fontSizeLabel,
                  ),
                ),
              ],
            ),
          ),

          // PESERTA SECTION
          _buildSectionHeader('PESERTA / ATTENDEE'),
          ListTile(
            leading: Icon(
              Icons.home_outlined,
              color: AppTheme.primaryColor,
            ),
            title: const Text('Beranda'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const HomeScreen()),
              );
            },
          ),
          ListTile(
            leading: Icon(
              Icons.event_outlined,
              color: AppTheme.primaryColor,
            ),
            title: const Text('Jelajahi Event'),
            onTap: () => _navigateTo(context, const EventListScreen()),
          ),
          ListTile(
            leading: Icon(
              Icons.confirmation_number_outlined,
              color: AppTheme.primaryColor,
            ),
            title: const Text('Tiket Saya'),
            onTap: () => _navigateTo(context, const TicketListScreen()),
          ),
          ListTile(
            leading: Icon(
              Icons.receipt_long_outlined,
              color: AppTheme.primaryColor,
            ),
            title: const Text('Riwayat Pesanan'),
            onTap: () => _navigateTo(context, const OrderListScreen()),
          ),
          ListTile(
            leading: Icon(
              Icons.help_outline,
              color: AppTheme.primaryColor,
            ),
            title: const Text('Lapor Kendala'),
            onTap: () => _navigateTo(context, const ReportFormScreen()),
          ),

          Divider(color: AppTheme.subtleGray),

          // PENYELENGGARA SECTION
          _buildSectionHeader('PENYELENGGARA / ORGANIZER'),
          ListTile(
            leading: Icon(
              Icons.business_center_outlined,
              color: AppTheme.primaryColor,
            ),
            title: const Text('Portal Penyelenggara'),
            subtitle: const Text('Dashboard, Event, Peserta & Staf'),
            onTap: () => _navigateTo(context, const OrganizerTabController()),
          ),

          Divider(color: AppTheme.subtleGray),

          // STAF CHECK-IN SECTION
          _buildSectionHeader('STAF EVENT / CHECK-IN'),
          ListTile(
            leading: Icon(
              Icons.qr_code_scanner,
              color: AppTheme.successColor,
            ),
            title: const Text('Portal Staf & Scanner'),
            subtitle: const Text('Scan QR & Riwayat Check-In'),
            onTap: () => _navigateTo(context, const StaffDashboardScreen()),
          ),

          Divider(color: AppTheme.subtleGray),

          // ADMIN SECTION
          _buildSectionHeader('ADMINISTRATOR PLATFORM'),
          ListTile(
            leading: Icon(
              Icons.admin_panel_settings_outlined,
              color: AppTheme.offBlack,
            ),
            title: const Text('Portal Admin'),
            subtitle: const Text('Moderasi Event & Laporan Kendala'),
            onTap: () => _navigateTo(context, const AdminTabController()),
          ),

          Divider(color: AppTheme.subtleGray),

          // TAMPILAN APLIKASI
          _buildSectionHeader('TAMPILAN APLIKASI'),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ThemeModeToggle(),
          ),

          Divider(color: AppTheme.subtleGray),

          // AKUN & NOTIFIKASI
          _buildSectionHeader('AKUN & NOTIFIKASI'),
          ListTile(
            leading: Icon(
              Icons.notifications_outlined,
              color: AppTheme.slateGray,
            ),
            title: const Text('Notifikasi'),
            onTap: () => _navigateTo(context, const NotificationListScreen()),
          ),
          ListTile(
            leading: Icon(Icons.login, color: AppTheme.slateGray),
            title: const Text('Masuk (Login)'),
            onTap: () => _navigateTo(context, const LoginScreen()),
          ),
          ListTile(
            leading: Icon(
              Icons.person_add_outlined,
              color: AppTheme.slateGray,
            ),
            title: const Text('Daftar Akun Baru'),
            onTap: () => _navigateTo(context, const RegisterScreen()),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: AppTheme.fontSizeCaption,
          fontWeight: FontWeight.w500,
          color: AppTheme.slateGray,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
