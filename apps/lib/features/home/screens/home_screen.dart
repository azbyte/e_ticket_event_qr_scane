import 'package:flutter/material.dart';

import '../../../app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_drawer.dart';
import '../../../core/widgets/brand_wordmark.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../models/user/user_role.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/event_provider.dart';
import '../../../routes/app_routes.dart';
import '../../events/screens/event_list_screen.dart';
import '../../events/widgets/event_card.dart';
import '../../notifications/screens/notification_list_screen.dart';

/// Home screen — public landing page (PRD sections 7.2 A).
///
/// Provides platform overview, role switch portals, and featured events showcase.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final EventProvider _eventProvider = EventProvider.instance;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _eventProvider.loadEvents();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthProvider.maybeOf(context);
    final isAuthenticated = auth?.isAuthenticated ?? false;
    final accountRoute = isAuthenticated
        ? AppRouter.homeRouteForRole(auth?.user?.role.name)
        : AppRoutes.login;
    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: AppTheme.pureWhite,
        foregroundColor: AppTheme.offBlack,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: AppTheme.subtleGray),
        ),
        title: const BrandWordmark(fontSize: 20),
        actions: [
          IconButton(
            icon: Icon(Icons.notifications_outlined, color: AppTheme.offBlack),
            tooltip: 'Notifikasi',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const NotificationListScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(
              isAuthenticated ? Icons.account_circle_outlined : Icons.login,
              color: AppTheme.offBlack,
            ),
            tooltip: isAuthenticated ? 'Portal Akun' : 'Masuk',
            onPressed: () {
              Navigator.of(context).pushNamed(accountRoute);
            },
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: RefreshIndicator(
        onRefresh: _eventProvider.loadEvents,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // -------------------------------------------------------------
              // 1. HERO BANNER
              // -------------------------------------------------------------
              Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.secondaryColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppTheme.primaryColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selamat Datang!',
                      style: TextStyle(
                        color: AppTheme.onBrand,
                        fontSize: AppTheme.fontSizeMetric,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Platform pengelolaan tiket acara dan pemindaian QR Code cerdas. Temukan event favorit Anda atau kelola acara dengan mudah.',
                      style: TextStyle(
                        color: AppTheme.ashGray,
                        fontSize: AppTheme.fontSizeBody,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: AppTheme.onBrand,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const EventListScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.search),
                      label: const Text(
                        'Jelajahi Semua Event',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),

              // -------------------------------------------------------------
              // 2. ROLE PORTALS (4 ROLES ACCESS)
              // -------------------------------------------------------------
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Akses Portal',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCardHeading,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.offBlack,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Sesuai Peran',
                      style: TextStyle(
                        color: AppTheme.slateGray,
                        fontSize: AppTheme.fontSizeLabel,
                      ),
                    ),
                  ],
                ),
              ),

              Builder(
                builder: (context) {
                  final auth = AuthProvider.maybeOf(context);
                  final role = auth?.user?.role;
                  final isAuthenticated = auth?.isAuthenticated ?? false;
                  final roleCards = <Widget>[
                    _buildRoleCard(
                      context: context,
                      title: 'Peserta',
                      subtitle: 'Beli & Lihat Tiket QR',
                      icon: Icons.confirmation_number_outlined,
                      color: AppTheme.primaryColor,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const EventListScreen(),
                          ),
                        );
                      },
                    ),
                    if (role == UserRole.organizer)
                      _buildRoleCard(
                        context: context,
                        title: 'Penyelenggara',
                        subtitle: 'Kelola Event & Staf',
                        icon: Icons.business_center_outlined,
                        color: AppTheme.primaryDarkColor,
                        onTap: () => Navigator.of(context).pushNamed(
                          AppRoutes.organizerDashboard,
                        ),
                      ),
                    if (role == UserRole.staff || role == UserRole.organizer)
                      _buildRoleCard(
                        context: context,
                        title: 'Staf Check-in',
                        subtitle: 'Pemindai QR Tiket',
                        icon: Icons.qr_code_scanner,
                        color: AppTheme.successColor,
                        onTap: () => Navigator.of(context).pushNamed(
                          AppRoutes.staffDashboard,
                        ),
                      ),
                    if (role == UserRole.admin)
                      _buildRoleCard(
                        context: context,
                        title: 'Admin Platform',
                        subtitle: 'Moderasi & Laporan',
                        icon: Icons.admin_panel_settings_outlined,
                        color: AppTheme.offBlack,
                        onTap: () => Navigator.of(context).pushNamed(
                          AppRoutes.adminDashboard,
                        ),
                      ),
                    if (!isAuthenticated)
                      _buildRoleCard(
                        context: context,
                        title: 'Masuk Akun',
                        subtitle: 'Login Penyelenggara & Staf',
                        icon: Icons.login,
                        color: AppTheme.offBlack,
                        onTap: () => Navigator.of(context).pushNamed(
                          AppRoutes.login,
                        ),
                      ),
                  ];

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GridView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            // Tinggi kartu tetap agar isi (avatar, judul, keterangan)
                            // selalu muat di layar sempit; rasio aspek membuat kartu
                            // memendek dan teks terpotong pada lebar 320 dp.
                            mainAxisExtent: 112,
                          ),
                      children: roleCards,
                      children: [
                        _buildRoleCard(
                          context: context,
                          title: 'Peserta',
                          subtitle: 'Beli & Lihat Tiket QR',
                          icon: Icons.confirmation_number_outlined,
                          color: AppTheme.primaryColor,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const EventListScreen(),
                              ),
                            );
                          },
                        ),
                        if (role == UserRole.organizer)
                          _buildRoleCard(
                            context: context,
                            title: 'Penyelenggara',
                            subtitle: 'Kelola Event & Staf',
                            icon: Icons.business_center_outlined,
                            color: AppTheme.primaryDarkColor,
                            onTap: () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.organizerDashboard),
                          ),
                        if (role == UserRole.staff ||
                            role == UserRole.organizer)
                          _buildRoleCard(
                            context: context,
                            title: 'Staf Check-in',
                            subtitle: 'Pemindai QR Tiket',
                            icon: Icons.qr_code_scanner,
                            color: AppTheme.successColor,
                            onTap: () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.staffDashboard),
                          ),
                        if (role == UserRole.admin)
                          _buildRoleCard(
                            context: context,
                            title: 'Admin Platform',
                            subtitle: 'Moderasi & Laporan',
                            icon: Icons.admin_panel_settings_outlined,
                            color: AppTheme.offBlack,
                            onTap: () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.adminDashboard),
                          ),
                        if (!isAuthenticated)
                          _buildRoleCard(
                            context: context,
                            title: 'Masuk Akun',
                            subtitle: 'Login Penyelenggara & Staf',
                            icon: Icons.login,
                            color: AppTheme.offBlack,
                            onTap: () =>
                                Navigator.of(context)
                                    .pushNamed(AppRoutes.login),
                          ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              // -------------------------------------------------------------
              // 3. FEATURED EVENTS SECTION
              // -------------------------------------------------------------
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Event Pilihan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCardHeading,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const EventListScreen(),
                          ),
                        );
                      },
                      child: const Text('Lihat Semua'),
                    ),
                  ],
                ),
              ),

              ListenableBuilder(
                listenable: _eventProvider,
                builder: (context, _) {
                  if (_eventProvider.isLoading) {
                    return const _FeaturedEventsSkeleton();
                  }
                  final events = _eventProvider.events;
                  if (events.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Column(
                          children: [
                            Icon(
                              Icons.event_busy,
                              size: 48,
                              color: AppTheme.neutral,
                            ),
                            const SizedBox(height: 12),
                            const Text('Belum ada event yang tersedia.'),
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: _eventProvider.loadEvents,
                              child: const Text('Muat Ulang'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: events.length,
                    itemBuilder: (context, index) {
                      return EventCard(event: events[index]);
                    },
                  );
                },
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      color: AppTheme.pureWhite,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppTheme.subtleGray, width: 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 20),
              ),
              const Spacer(),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizeBodyLarge,
                  color: AppTheme.offBlack,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: AppTheme.slateGray,
                  fontSize: AppTheme.fontSizeCaption,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kerangka bagian "Event Pilihan" saat daftar event sedang dimuat.
///
/// Menampilkan dua kerangka `EventCard` (banner 140 + isi kartu) sehingga
/// tinggi blok hampir sama dengan dua kartu asli; konten yang muncul setelah
/// data tersedia tidak menggeser bagian di bawahnya secara mendadak.
class _FeaturedEventsSkeleton extends StatelessWidget {
  const _FeaturedEventsSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat event pilihan',
      child: Column(
        children: <Widget>[
          for (var index = 0; index < 2; index++) const SkeletonEventCard(),
        ],
      ),
    );
  }
}
