/// Admin profile screen (/admin/profile) for Platform Admin (PRD Section 6.1, FR-80).
///
/// Identitas visual (header, kanvas, permukaan kartu, tipografi, radius) memakai
/// komponen bersama yang sama dengan halaman Organizer, sedangkan susunan isinya
/// tetap berfokus pada akun admin dan pintasan modul administrasi.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/theme_mode_toggle.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class AdminProfileScreen extends StatelessWidget {
  const AdminProfileScreen({super.key, this.embedded = false});

  final bool embedded;

  Future<void> _logout(BuildContext context) async {
    final navigator = Navigator.of(context);
    await context.read<AuthProvider>().logout();
    if (context.mounted) {
      navigator.pushNamedAndRemoveUntil(AppRoutes.initial, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = Consumer<AuthProvider>(
      builder: (context, auth, _) {
        final user = auth.user;
        final name = user?.name ?? 'Super Admin';
        final email = user?.email ?? 'Email belum tersedia';
        final theme = Theme.of(context);
        final initial = name.trim().isEmpty
            ? 'A'
            : name.trim()[0].toUpperCase();

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final gutter = AdminSurface.gutterFor(width);
            // Ukuran avatar mengikuti lebar layar dengan batas minimum dan
            // maksimum agar tetap proporsional dari ponsel 320 dp sampai web.
            final avatarRadius = (width * 0.105).clamp(36.0, 48.0);
            return AdminContentFrame(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  gutter == 16 ? 0 : 8,
                  gutter,
                  32,
                ),
                children: <Widget>[
                  if (embedded) ...<Widget>[const SizedBox(height: 16)],
                  Center(
                    child: CircleAvatar(
                      key: const Key('admin-profile-avatar'),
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
                  const Center(
                    child: AdminStatusChip(
                      label: 'Administrator Platform (Hak Akses Penuh)',
                      tone: AdminTone.brand,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const AdminSectionHeader(title: 'Informasi Akun'),
                  const SizedBox(height: 8),
                  AdminCard(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: <Widget>[
                        _buildInfoTile(
                          icon: Icons.person_outline,
                          label: 'Nama Lengkap',
                          value: name,
                        ),
                        const _AdminCardDivider(),
                        _buildInfoTile(
                          icon: Icons.email_outlined,
                          label: 'Alamat Email',
                          value: email,
                        ),
                        const _AdminCardDivider(),
                        _buildInfoTile(
                          icon: Icons.security_outlined,
                          label: 'Tingkat Otoritas',
                          value: 'Full Administrative Access (Super Admin)',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AdminSectionHeader(
                    title: 'Menu Administrasi Bisnis & Pengaturan',
                  ),
                  const SizedBox(height: 8),
                  AdminCard(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: <Widget>[
                        _buildMenuTile(
                          icon: Icons.inventory_2_outlined,
                          title: 'Manajemen Paket Layanan',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.adminPackages,
                          ),
                        ),
                        const _AdminCardDivider(),
                        _buildMenuTile(
                          icon: Icons.card_membership_outlined,
                          title: 'Langganan Organizer',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.adminSubscriptions,
                          ),
                        ),
                        const _AdminCardDivider(),
                        _buildMenuTile(
                          icon: Icons.monetization_on_outlined,
                          title: 'Transaksi & Pendapatan Platform',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.adminTransactions,
                          ),
                        ),
                        const _AdminCardDivider(),
                        _buildMenuTile(
                          icon: Icons.settings_outlined,
                          title: 'Pengaturan Komisi & Platform',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.adminSettings,
                          ),
                        ),
                        const _AdminCardDivider(),
                        _buildMenuTile(
                          icon: Icons.history_outlined,
                          title: 'Audit Log Tindakan Admin',
                          onTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.adminAuditLog,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AdminSectionHeader(title: 'Tampilan Aplikasi'),
                  const SizedBox(height: 8),
                  AdminCard(
                    padding: const EdgeInsets.all(12),
                    child: const ThemeModeToggle(),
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
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text(
                      'Keluar dari Akun Admin',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () => _logout(context),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (embedded) return content;
    return AdminShell(title: 'Profil Administrator', child: content);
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
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.primaryColor),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: AppTheme.offBlack,
          fontSize: AppTheme.fontSizeBody,
        ),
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
class _AdminCardDivider extends StatelessWidget {
  const _AdminCardDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    color: AppTheme.subtleGray,
    indent: 16,
    endIndent: 16,
  );
}
