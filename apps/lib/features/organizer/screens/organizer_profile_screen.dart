/// Profil dan pengaturan akun Organizer (tab "Profil").
///
/// Selain data akun, halaman ini menjadi rumah fitur pendukung yang tidak
/// memiliki menu sendiri pada bottom navigation: Paket & Langganan serta Pusat
/// Bantuan. Pengelolaan Tim & Staf tetap berada pada konteks event (detail
/// event) karena membutuhkan event yang dipilih.
///
/// Identitas visual (header, kanvas, permukaan kartu, tipografi, radius) memakai
/// komponen bersama yang sama dengan Dashboard dan Scan QR
/// ([OrganizerAppBar], [OrganizerPageBackground], [OrganizerSurface]), sedangkan
/// susunan isinya tetap berfokus pada akun dan pengaturan pengguna.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/theme_mode_toggle.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../shell/organizer_content_frame.dart';
import '../shell/organizer_page_background.dart';
import '../shell/organizer_shell.dart';
import '../shell/organizer_surface.dart';

class OrganizerProfileScreen extends StatelessWidget {
  const OrganizerProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    await context.read<AuthProvider>().logout();
    if (context.mounted) {
      navigator.pushNamedAndRemoveUntil(AppRoutes.initial, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return OrganizerShell(
      currentRoute: AppRoutes.organizerProfile,
      title: 'Profil',
      // Header dan latar sama dengan Dashboard/Scan QR: posisi ikon notifikasi
      // identik dan kanvas hangat menyambung tanpa sambungan.
      brandHeader: true,
      backgroundColor: AppTheme.warmCanvas,
      background: const OrganizerPageBackground(),
      child: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          final user = auth.user;
          final name = user?.name ?? 'Pengguna';
          final email = user?.email ?? '-';
          final roleLabel = user?.role.label ?? 'Penyelenggara';
          final theme = Theme.of(context);
          final initial = name.trim().isEmpty
              ? 'P'
              : name.trim()[0].toUpperCase();

          return LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              // Jarak tepi dan ukuran avatar mengikuti lebar layar dengan batas
              // minimum/maksimum agar tetap proporsional dari ponsel kecil
              // (320 dp) sampai tablet/web.
              final gutter = OrganizerSurface.gutterFor(width);
              final avatarRadius = (width * 0.105).clamp(36.0, 48.0);
              return OrganizerContentFrame(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    width < 360 ? 16 : 24,
                    gutter,
                    32,
                  ),
                  children: <Widget>[
                    Center(
                      child: CircleAvatar(
                        key: const Key('profile-avatar'),
                        radius: avatarRadius,
                        backgroundColor: AppTheme.primaryColor,
                        child: Text(
                          initial,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.onBrand,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                        color: AppTheme.offBlack,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeLabel,
                        color: AppTheme.slateGray,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(child: _buildRoleChip(roleLabel)),
                    const SizedBox(height: 24),
                    _buildSectionTitle(theme, 'Informasi Akun'),
                    const SizedBox(height: 8),
                    _buildCard(
                      child: Column(
                        children: <Widget>[
                          _buildInfoTile(
                            icon: Icons.person_outline,
                            label: 'Nama',
                            value: name,
                          ),
                          const _CardDivider(),
                          _buildInfoTile(
                            icon: Icons.email_outlined,
                            label: 'Email',
                            value: email,
                          ),
                          const _CardDivider(),
                          _buildInfoTile(
                            icon: Icons.badge_outlined,
                            label: 'Peran',
                            value: roleLabel,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionTitle(theme, 'Pengaturan & Bantuan'),
                    const SizedBox(height: 8),
                    _buildCard(
                      child: Column(
                        children: <Widget>[
                          _buildMenuTile(
                            icon: Icons.edit_outlined,
                            title: 'Edit Profil',
                            subtitle: 'Ubah nama yang tampil pada akun',
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.profileEdit,
                            ),
                          ),
                          const _CardDivider(),
                          _buildMenuTile(
                            icon: Icons.stars_outlined,
                            title: 'Paket & Langganan',
                            subtitle: 'Lihat paket aktif dan riwayat transaksi',
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.organizerPlans,
                            ),
                          ),
                          const _CardDivider(),
                          _buildMenuTile(
                            icon: Icons.help_outline,
                            title: 'Pusat Bantuan & Laporan',
                            subtitle: 'FAQ dan laporan kendala penyelenggara',
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.organizerSupport,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionTitle(theme, 'Tampilan'),
                    const SizedBox(height: 8),
                    _buildCard(
                      child: const Padding(
                        padding: EdgeInsets.all(12),
                        child: ThemeModeToggle(),
                      ),
                    ),
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppTheme.pureWhite,
                        foregroundColor: AppTheme.errorColor,
                        side: BorderSide(color: AppTheme.errorColor),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _logout(context),
                      icon: const Icon(Icons.logout, size: 18),
                      label: const Text(
                        'Logout',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Permukaan kartu standar halaman Organizer (putih, radius 16, shadow).
  Widget _buildCard({required Widget child}) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: OrganizerSurface.cardDecoration(),
      child: Material(color: Colors.transparent, child: child),
    );
  }

  Widget _buildSectionTitle(ThemeData theme, String title) {
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: AppTheme.fontSizeBodyLarge,
        letterSpacing: -0.2,
        color: AppTheme.offBlack,
      ),
    );
  }

  Widget _buildRoleChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.softPeachBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTheme.fontSizeCaption,
          fontWeight: FontWeight.w600,
          color: AppTheme.primaryColor,
        ),
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.primaryColor),
      title: Text(
        label,
        style: TextStyle(
          color: AppTheme.offBlack,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        value,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: AppTheme.slateGray),
      ),
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.primaryColor),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: AppTheme.offBlack,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: AppTheme.slateGray),
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: 20,
        color: AppTheme.slateGray,
      ),
      onTap: onTap,
    );
  }
}

/// Garis pemisah antar item di dalam satu permukaan kartu.
class _CardDivider extends StatelessWidget {
  const _CardDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      color: AppTheme.subtleGray,
      indent: 16,
      endIndent: 16,
    );
  }
}
