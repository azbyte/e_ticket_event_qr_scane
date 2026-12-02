/// Notification list screen (PRD section: Notifications).
///

library;

import 'package:flutter/material.dart';

import '../../../providers/notification_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/skeleton/skeleton.dart';

class NotificationListScreen extends StatefulWidget {
  const NotificationListScreen({super.key, this.notificationProvider});

  final NotificationProvider? notificationProvider;

  @override
  State<NotificationListScreen> createState() => _NotificationListScreenState();
}

class _NotificationListScreenState extends State<NotificationListScreen> {
  late final NotificationProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = widget.notificationProvider ?? NotificationProvider();
    // Halaman ini adalah sumber kebenaran isi notifikasi: muat ulang saat dibuka
    // agar notifikasi yang baru masuk ikut tampil dan angka badge pada header
    // (state yang sama) kembali sinkron.
    //
    // Dijalankan setelah frame pertama karena `loadNotifications` memberi tahu
    // listener segera (status loading); bila dipanggil saat initState, badge pada
    // AppBar halaman sebelumnya bisa ditandai perlu dibangun ulang di tengah
    // proses build route ini.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _provider.loadNotifications(force: true);
    });
  }

  IconData _getIconForType(String? type) {
    switch (type) {
      case 'event_approved':
        return Icons.event_available;
      case 'report_update':
        return Icons.support_agent;
      case 'check_in_sync':
        return Icons.sync;
      case 'staff_invite':
        return Icons.badge;
      default:
        return Icons.notifications;
    }
  }

  Color _getColorForType(String? type) {
    switch (type) {
      case 'event_approved':
        return AppTheme.successColor;
      case 'report_update':
        return AppTheme.primaryColor;
      case 'check_in_sync':
        return AppTheme.successColor;
      case 'staff_invite':
        return AppTheme.primaryDarkColor;
      default:
        return AppTheme.brandInk;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) {
        final notifications = _provider.notifications;
        final unreadCount = _provider.unreadCount;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              unreadCount > 0 ? 'Notifikasi ($unreadCount)' : 'Notifikasi',
            ),
            actions: [
              if (unreadCount > 0)
                TextButton(
                  onPressed: () async {
                    await _provider.markAllAsRead();
                  },
                  child: const Text('Tandai Semua Dibaca'),
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => _provider.loadNotifications(force: true),
            child: _provider.isLoading
                ? const _NotificationListSkeleton()
                : notifications.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.notifications_off_outlined,
                          size: 64,
                          color: AppTheme.textMuted,
                        ),
                        const SizedBox(height: 12),
                        const Text('Belum ada pemberitahuan baru.'),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16.0),
                    itemCount: notifications.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = notifications[index];
                      final id = item['id'] as String;
                      final title = item['title'] as String? ?? 'Pemberitahuan';
                      final message = item['message'] as String? ?? '';
                      final type = item['type'] as String?;
                      final isRead = item['is_read'] == true;

                      return Card(
                        elevation: 0,
                        color: isRead
                            ? AppTheme.surfaceColor
                            : AppTheme.pureWhite,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isRead
                                ? AppTheme.subtleGray
                                : AppTheme.primaryColor
                                      .withValues(alpha: 0.4),
                          ),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            if (!isRead) {
                              _provider.markAsRead(id);
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  backgroundColor: _getColorForType(type)
                                      .withValues(alpha: 0.12),
                                  child: Icon(
                                    _getIconForType(type),
                                    color: _getColorForType(type),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              title,
                                              style: TextStyle(
                                                fontWeight: isRead
                                                    ? FontWeight.w400
                                                    : FontWeight.w600,
                                                fontSize: AppTheme.fontSizeBody,
                                              ),
                                            ),
                                          ),
                                          if (!isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: AppTheme.primaryColor,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        message,
                                        style: TextStyle(
                                          fontSize: AppTheme.fontSizeLabel,
                                          color: isRead
                                              ? AppTheme.neutralStrong
                                              : AppTheme.offBlack,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }

}

/// Kerangka daftar notifikasi: empat kartu dengan avatar ikon, judul, pesan,
/// dan waktu — padding 16 dan jarak 10 sama seperti daftar asli.
class _NotificationListSkeleton extends StatelessWidget {
  const _NotificationListSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat notifikasi',
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          SkeletonNotificationTile(),
          SkeletonNotificationTile(),
          SkeletonNotificationTile(),
          SkeletonNotificationTile(),
        ],
      ),
    );
  }
}