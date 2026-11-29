/// Notification state provider (PRD section: Notifications).
///
/// State management for app notifications, alert badges, and read status.
library;

import 'package:flutter/foundation.dart';

import '../services/notification/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  NotificationProvider({NotificationService? notificationService})
      : _notificationService = notificationService ?? NotificationService();

  final NotificationService _notificationService;

  List<Map<String, dynamic>> _notifications = [];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;

  List<Map<String, dynamic>> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// `true` setelah daftar notifikasi pernah berhasil dimuat.
  ///
  /// Dipakai header agar data hanya dimuat sekali saat aplikasi dibuka, bukan
  /// setiap kali berpindah tab.
  bool get hasLoaded => _hasLoaded;

  /// Jumlah notifikasi belum dibaca — satu-satunya sumber angka badge.
  int get unreadCount => _notifications.where((n) => !_isRead(n)).length;

  /// Status baca sebuah notifikasi.
  ///
  /// Backend mengirim `read_at` (null bila belum dibaca) sedangkan fixture mock
  /// memakai `is_read`. Keduanya diterima agar jumlah belum dibaca benar pada
  /// kedua mode.
  static bool _isRead(Map<String, dynamic> notification) {
    if (notification['is_read'] == true) return true;
    final readAt = notification['read_at'];
    return readAt != null && '$readAt'.isNotEmpty;
  }

  /// Memuat daftar notifikasi.
  ///
  /// [force] memaksa pemuatan ulang walau data sudah pernah dimuat (dipakai
  /// setelah kembali dari halaman notifikasi).
  Future<bool> loadNotifications({
    Map<String, dynamic>? query,
    bool force = false,
  }) async {
    if (!force && _hasLoaded && query == null) return true;
    _setLoading(true);
    _error = null;
    try {
      final list = await _notificationService.listNotifications(query: query);
      _notifications = list;
      _hasLoaded = true;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Memuat data hanya bila belum pernah dimuat.
  ///
  /// Dipakai header pada frame pertama agar badge menampilkan jumlah sebenarnya
  /// tanpa memicu permintaan berulang saat berpindah tab.
  Future<void> loadIfNeeded() async {
    if (_hasLoaded || _isLoading) return;
    await loadNotifications();
  }

  /// Menandai satu notifikasi sebagai dibaca.
  ///
  /// State diperbarui lebih dulu agar badge langsung berkurang, lalu
  /// disinkronkan ke backend. Bila backend menolak, daftar dimuat ulang supaya
  /// angka badge kembali sesuai data server.
  Future<void> markAsRead(String notificationId) async {
    final idx = _notifications.indexWhere((n) => n['id'] == notificationId);
    if (idx != -1 && _isRead(_notifications[idx])) return;
    if (idx != -1) {
      _notifications[idx] = <String, dynamic>{
        ..._notifications[idx],
        'is_read': true,
      };
      notifyListeners();
    }
    try {
      await _notificationService.markAsRead(notificationId);
    } catch (_) {
      await loadNotifications(force: true);
    }
  }

  /// Menandai seluruh notifikasi sebagai dibaca.
  Future<void> markAllAsRead() async {
    if (unreadCount == 0) return;
    _notifications = _notifications
        .map((n) => <String, dynamic>{...n, 'is_read': true})
        .toList(growable: false);
    notifyListeners();
    try {
      await _notificationService.markAllAsRead();
    } catch (_) {
      await loadNotifications(force: true);
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
