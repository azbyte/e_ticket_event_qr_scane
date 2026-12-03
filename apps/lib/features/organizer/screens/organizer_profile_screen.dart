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

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as app_date;
import '../../../core/widgets/theme_mode_toggle.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_plans/organizer_plans_service.dart';
import '../shell/organizer_content_frame.dart';
import '../shell/organizer_page_background.dart';
import '../shell/organizer_shell.dart';
import '../shell/organizer_surface.dart';

class OrganizerProfileScreen extends StatefulWidget {
  const OrganizerProfileScreen({super.key, this.plansService});

  final OrganizerPlansService? plansService;

  @override
  State<OrganizerProfileScreen> createState() => _OrganizerProfileScreenState();
}

class _OrganizerProfileScreenState extends State<OrganizerProfileScreen> {
  late final OrganizerPlansService _plansService =
      widget.plansService ?? OrganizerPlansService.instance;

  OrganizerSubscriptionModel? _subscription;
  bool _loadingSubscription = true;
  String? _subscriptionError;

  @override
  void initState() {
    super.initState();
    _loadSubscription();
  }

  String _errorMessage(Object error) {
    if (error is AppException) return error.message;
    if (error is FormatException) return error.message;
    return error.toString();
  }

  Future<void> _loadSubscription() async {
    if (mounted) {
      setState(() {
        _loadingSubscription = true;
        _subscriptionError = null;
      });
    }
    try {
      final sub = await _plansService.getCurrentSubscription();
      if (!mounted) return;
      setState(() {
        _subscription = sub;
        _loadingSubscription = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _subscriptionError = _errorMessage(error);
        _loadingSubscription = false;
      });
    }
  }

  Future<void> _openPlans() async {
    await Navigator.pushNamed(context, AppRoutes.organizerPlans);
    if (mounted) {
      await _loadSubscription();
    }
  }

  _SubscriptionPresentation? _resolveSubscriptionPresentation() {
    if (_loadingSubscription || _subscriptionError != null) {
      return null;
    }
    final sub = _subscription;
    if (sub == null) {
      return _SubscriptionPresentation(
        headerLabel: 'Belum Berlangganan',
        tileSubtitle: 'Belum berlangganan paket apa pun',
        badgeLabel: 'Belum Berlangganan',
        icon: Icons.stars_outlined,
        foreground: AppTheme.slateGray,
        background: AppTheme.warmLightGray,
      );
    }

    switch (sub.status) {
      case 'active':
        final endLabel = app_date.DateUtils.formatDate(sub.endDate);
        final detail = sub.pendingPayment != null
            ? 'Ada pembayaran upgrade tertunda'
            : 'Aktif hingga $endLabel';
        return _SubscriptionPresentation(
          headerLabel: 'Berlangganan · ${sub.planName}',
          tileSubtitle: 'Paket ${sub.planName} • $detail',
          badgeLabel: 'Berlangganan',
          icon: Icons.verified_outlined,
          foreground: AppTheme.successColor,
          background: AppTheme.softGreenBg,
        );
      case 'pending_payment':
        return _SubscriptionPresentation(
          headerLabel: 'Menunggu Bayar · ${sub.planName}',
          tileSubtitle: 'Paket ${sub.planName} • Menunggu pembayaran',
          badgeLabel: 'Menunggu Bayar',
          icon: Icons.schedule,
          foreground: AppTheme.warningColor,
          background: AppTheme.softAmberBg,
        );
      case 'suspended':
        return _SubscriptionPresentation(
          headerLabel: 'Ditangguhkan · ${sub.planName}',
          tileSubtitle: 'Paket ${sub.planName} • Langganan ditangguhkan',
          badgeLabel: 'Ditangguhkan',
          icon: Icons.pause_circle_outline,
          foreground: AppTheme.errorColor,
          background: AppTheme.softRedBg,
        );
      case 'expired':
        return _SubscriptionPresentation(
          headerLabel: 'Langganan Berakhir',
          tileSubtitle: 'Masa aktif paket ${sub.planName} telah berakhir',
          badgeLabel: 'Berakhir',
          icon: Icons.event_busy_outlined,
          foreground: AppTheme.slateGray,
          background: AppTheme.warmLightGray,
        );
      case 'cancelled':
      default:
        return _SubscriptionPresentation(
          headerLabel: 'Belum Berlangganan',
          tileSubtitle: 'Langganan dibatalkan — belum ada paket aktif',
          badgeLabel: 'Belum Berlangganan',
          icon: Icons.stars_outlined,
          foreground: AppTheme.slateGray,
          background: AppTheme.warmLightGray,
        );
    }
  }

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
          final presentation = _resolveSubscriptionPresentation();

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
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _buildRoleChip(roleLabel),
                          if (presentation != null)
                            _buildSubscriptionChip(presentation),
                        ],
                      ),
                    ),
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
                          const _CardDivider(),
                          _buildSubscriptionTile(presentation),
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
                            onTap: _openPlans,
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

  Widget _buildSubscriptionChip(_SubscriptionPresentation presentation) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('profile-subscription-badge'),
        borderRadius: BorderRadius.circular(20),
        onTap: _openPlans,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: presentation.background,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(presentation.icon, size: 14, color: presentation.foreground),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  presentation.headerLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    fontWeight: FontWeight.w600,
                    color: presentation.foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill({
    required String label,
    required Color foreground,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppTheme.fontSizeMicro,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }

  Widget _buildSubscriptionTile(_SubscriptionPresentation? presentation) {
    final String subtitle;
    final Widget trailing;
    final VoidCallback onTap;

    if (_loadingSubscription) {
      subtitle = 'Memuat status langganan...';
      trailing = const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
      onTap = _openPlans;
    } else if (_subscriptionError != null) {
      subtitle = 'Gagal memuat status: $_subscriptionError';
      trailing = IconButton(
        key: const Key('profile-subscription-retry'),
        tooltip: 'Muat ulang status langganan',
        icon: Icon(Icons.refresh, color: AppTheme.primaryColor),
        onPressed: _loadSubscription,
      );
      onTap = _loadSubscription;
    } else {
      subtitle =
          presentation?.tileSubtitle ?? 'Belum berlangganan paket apa pun';
      trailing = Icon(
        Icons.chevron_right,
        size: 20,
        color: AppTheme.slateGray,
      );
      onTap = _openPlans;
    }

    return ListTile(
      key: const Key('profile-subscription-status-tile'),
      leading: Icon(
        Icons.workspace_premium_outlined,
        color: AppTheme.primaryColor,
      ),
      title: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            'Status Langganan',
            style: TextStyle(
              color: AppTheme.offBlack,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (presentation != null)
            _buildStatusPill(
              label: presentation.badgeLabel,
              foreground: presentation.foreground,
              background: presentation.background,
            ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: AppTheme.slateGray),
        ),
      ),
      trailing: trailing,
      onTap: onTap,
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

class _SubscriptionPresentation {
  const _SubscriptionPresentation({
    required this.headerLabel,
    required this.tileSubtitle,
    required this.badgeLabel,
    required this.icon,
    required this.foreground,
    required this.background,
  });

  final String headerLabel;
  final String tileSubtitle;
  final String badgeLabel;
  final IconData icon;
  final Color foreground;
  final Color background;
}
