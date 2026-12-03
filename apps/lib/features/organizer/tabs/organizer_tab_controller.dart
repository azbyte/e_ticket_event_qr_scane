/// Kompatibilitas navigasi Organizer (PRD section 7.4).
///
/// Sebelumnya kelas ini membuat bottom navigation kedua (Dashboard, Event,
/// Peserta, Staf) yang tumpang tindih dengan [OrganizerShell]. Sekarang seluruh
/// pintu masuk Organizer memakai [OrganizerDashboardScreen] agar hanya ada satu
/// sistem navigasi dengan tiga menu utama (Dashboard, Scan QR, Profil).
library;

import 'package:flutter/material.dart';

import '../../../app_router.dart';
import '../../../models/user/user_role.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../screens/organizer_dashboard_screen.dart';
import '../shell/access_denied_screen.dart';

class OrganizerTabController extends StatelessWidget {
  const OrganizerTabController({super.key, this.initialIndex = 0});

  /// Dipertahankan agar pemanggil lama tetap kompatibel. Navigasi kini
  /// dikelola oleh [OrganizerShell], sehingga nilai ini tidak lagi dipakai.
  final int initialIndex;

  @override
  Widget build(BuildContext context) {
    final auth = AuthProvider.maybeOf(context);
    if (auth != null &&
        !auth.isRestoringSession &&
        (!auth.isAuthenticated || auth.user?.role != UserRole.organizer)) {
      return AccessDeniedScreen(
        reason: auth.isAuthenticated
            ? 'Halaman ini khusus untuk Penyelenggara Acara (Organizer).'
            : 'Silakan masuk sebagai Penyelenggara untuk mengakses portal ini.',
        returnRoute: auth.isAuthenticated
            ? AppRouter.homeRouteForRole(auth.user?.role.name)
            : AppRoutes.login,
      );
    }
    return const OrganizerDashboardScreen();
  }
}
