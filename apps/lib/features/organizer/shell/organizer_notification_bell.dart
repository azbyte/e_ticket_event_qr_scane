/// Ikon notifikasi beserta badge jumlah belum dibaca pada AppBar Organizer.
///
/// Badge **tidak** memakai angka statis: jumlahnya berasal dari
/// [NotificationProvider] — sumber state yang sama dengan halaman daftar
/// notifikasi — sehingga:
/// - badge hanya tampil bila benar-benar ada notifikasi belum dibaca,
/// - angka mengikuti data terbaru (reaktif lewat `watch`),
/// - perubahan status baca langsung tercermin tanpa memuat ulang halaman.
///
/// Badge diposisikan menempel pada sudut kanan atas glyph ikon (bukan pada tepi
/// kotak area sentuh 44 dp), sehingga jaraknya proporsional.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../providers/notification_provider.dart';
import '../../notifications/screens/notification_list_screen.dart';

class OrganizerNotificationBell extends StatefulWidget {
  const OrganizerNotificationBell({super.key});

  /// Sisi area sentuh ikon; sama dengan [IconButton] di header.
  static const double tapTargetSize = 44;

  /// Batas tampilan angka; jumlah lebih besar diringkas menjadi `99+`.
  static const int compactThreshold = 99;

  /// Label badge untuk [unreadCount] (`''` bila tidak ada yang perlu ditampilkan).
  @visibleForTesting
  static String badgeLabel(int unreadCount) {
    if (unreadCount <= 0) return '';
    return unreadCount > compactThreshold
        ? '$compactThreshold+'
        : '$unreadCount';
  }

  @override
  State<OrganizerNotificationBell> createState() =>
      _OrganizerNotificationBellState();
}

class _OrganizerNotificationBellState extends State<OrganizerNotificationBell> {
  @override
  void initState() {
    super.initState();
    // Muat sekali setelah frame pertama: header boleh tampil lebih dulu, dan
    // kegagalan jaringan tidak menghalangi halaman dirender. Provider bersifat
    // opsional agar header tetap dapat dipakai pada widget test yang tidak
    // menyediakan state notifikasi.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotificationProvider?>()?.loadIfNeeded();
    });
  }

  Future<void> _openNotifications() async {
    final provider = context.read<NotificationProvider?>();
    // Halaman notifikasi memakai state yang sama, sehingga perubahan status baca
    // di sana langsung memperbarui badge ini tanpa perlu memuat ulang di sini.
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => NotificationListScreen(notificationProvider: provider),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // `watch` membuat badge ikut berubah setiap state notifikasi diperbarui.
    final unreadCount =
        context.watch<NotificationProvider?>()?.unreadCount ?? 0;
    final label = OrganizerNotificationBell.badgeLabel(unreadCount);

    return SizedBox(
      width: OrganizerNotificationBell.tapTargetSize,
      height: OrganizerNotificationBell.tapTargetSize,
      child: Stack(
        // Badge boleh sedikit melewati kotak ikon agar duduk di sudut glyph.
        clipBehavior: Clip.none,
        children: <Widget>[
          IconButton(
            key: const Key('organizer-notification-button'),
            tooltip: 'Notifikasi',
            onPressed: _openNotifications,
            icon: const Icon(Icons.notifications_outlined, size: 22),
            style: IconButton.styleFrom(
              foregroundColor: AppTheme.offBlack,
              // Tanpa bidang background: hanya ikon di atas latar halaman.
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              minimumSize: const Size(
                OrganizerNotificationBell.tapTargetSize,
                OrganizerNotificationBell.tapTargetSize,
              ),
              fixedSize: const Size(
                OrganizerNotificationBell.tapTargetSize,
                OrganizerNotificationBell.tapTargetSize,
              ),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.padded,
              shape: const CircleBorder(),
            ),
          ),
          if (label.isNotEmpty)
            Positioned(
              // Glyph 22 dp berada di tengah kotak 44 dp (11–33 dp). Badge 18 dp
              // di `top/right: 4` menempel pada sudut kanan atas glyph, bukan
              // menggantung di tepi kotak area sentuh.
              top: 4,
              right: 4,
              child: IgnorePointer(child: _UnreadBadge(label: label)),
            ),
        ],
      ),
    );
  }
}

/// Badge jumlah notifikasi belum dibaca.
///
/// Bentuknya pill (bukan lingkaran paksa) supaya angka dua digit dan `99+`
/// tetap proporsional; angka satu digit tetap tampil sebagai lingkaran 18 dp.
class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('organizer-notification-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.errorColor,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppTheme.pureWhite, width: 1.5),
      ),
      child: Text(
        label,
        key: const Key('organizer-notification-badge-label'),
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppTheme.pureWhite,
          fontSize: AppTheme.fontSizeMicro,
          height: 1.1,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
