/// Authentication state provider (PRD section 4.1).
///
/// Requires package `provider` added to pubspec.yaml (PRD section 8.1).
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../core/errors/app_exception.dart';
import '../core/services/session_service.dart';
import '../models/user/user_model.dart';
import '../services/auth/auth_service.dart';

/// Field formulir login yang terkait dengan pesan error dari backend.
///
/// Dipakai layar login agar pesan tampil di bawah field yang tepat, bukan
/// sebagai satu banner umum.
enum AuthErrorField {
  /// Email/username tidak terdaftar.
  identity,

  /// Password tidak cocok dengan akun.
  password,

  /// Error umum (jaringan, akun dinonaktifkan, sesi berakhir, dsb.).
  form,
}

class AuthProvider extends ChangeNotifier {
  AuthProvider(this._authService) {
    _sessionInvalidation = SessionService.instance.onSessionInvalidated.listen(
      (_) => _onSessionInvalidated(),
    );
  }

  final AuthService _authService;

  StreamSubscription<void>? _sessionInvalidation;
  bool _disposed = false;

  UserModel? _user;
  bool _isLoading = false;
  bool _isRestoringSession = false;
  String? _error;
  AuthErrorField? _errorField;

  /// Pesan yang ditampilkan ketika server menolak token tersimpan (HTTP 401)
  /// sehingga sesi berakhir di tengah pemakaian.
  static const String sessionExpiredMessage =
      'Sesi Anda telah berakhir. Silakan masuk kembali.';

  static const String _genericErrorMessage =
      'Terjadi kesalahan. Silakan coba lagi.';

  /// Pesan untuk akun yang tidak terdaftar (email/username salah).
  static const String accountNotFoundMessage = 'Akun tidak ditemukan.';

  /// Pesan untuk password yang tidak cocok.
  static const String wrongPasswordMessage = 'Password salah.';

  static AuthProvider? maybeOf(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<AuthProvider>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  UserModel? get user => _user;
  bool get isLoading => _isLoading;

  /// `true` hanya selama pemulihan sesi awal (`restoreSession`).
  ///
  /// `AuthGate` memakai nilai ini untuk menampilkan layar loading, bukan
  /// [isLoading]. Tanpa pemisahan ini, menekan `Masuk` membuat `AuthGate`
  /// mengganti `LoginScreen` dengan layar loading sehingga state form — dan
  /// pesan error yang baru diterima — ikut terbuang.
  bool get isRestoringSession => _isRestoringSession;

  bool get isAuthenticated => _user != null;
  String? get error => _error;

  /// Field yang terkait dengan [error]; `null` bila tidak ada error.
  ///
  /// Layar login memakai nilai ini untuk menaruh pesan pada field yang tepat
  /// (identitas atau password) dan hanya memakai banner untuk [AuthErrorField.form].
  AuthErrorField? get errorField => _errorField;

  Future<void> restoreSession() async {
    _isRestoringSession = true;
    _setLoading(true);
    try {
      _user = UserModel.fromJson(await _authService.me());
    } catch (_) {
      await _authService.logout();
      _user = null;
    } finally {
      _isRestoringSession = false;
      _setLoading(false);
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    bool persistSession = true,
  }) async {
    _setLoading(true);
    _error = null;
    _errorField = null;
    try {
      final data = await _authService.login(
        email: email,
        password: password,
        persistSession: persistSession,
      );
      _user = UserModel.fromJson(data);
      notifyListeners();
      return true;
    } catch (e) {
      final failure = _loginFailure(e);
      _error = failure.message;
      _errorField = failure.field;
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _error = null;
    _errorField = null;
    try {
      final data = await _authService.register(
        name: name,
        email: email,
        password: password,
      );
      _user = UserModel.fromJson(data);
      notifyListeners();
      return true;
    } catch (e) {
      _error = _messageForError(e);
      _errorField = AuthErrorField.form;
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updateProfile({required String name, String? username}) async {
    _setLoading(true);
    _error = null;
    _errorField = null;
    try {
      final response = await _authService.updateProfile(
        name: name,
        username: username,
      );
      _user = UserModel.fromJson(response);
      notifyListeners();
      return true;
    } catch (e) {
      _error = _messageForError(e);
      _errorField = AuthErrorField.form;
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> logout() async {
    try {
      await _authService.logout();
    } finally {
      _user = null;
      // Logout adalah tindakan sadar pengguna, bukan kegagalan: jangan sisakan
      // pesan error (termasuk yang mungkin diisi oleh invalidasi sesi).
      _error = null;
      _errorField = null;
      notifyListeners();
    }
  }

  void setUser(UserModel? user) {
    _user = user;
    notifyListeners();
  }

  void clearError() {
    if (_error == null && _errorField == null) return;
    _error = null;
    _errorField = null;
    // Memberi tahu UI agar banner error ikut hilang saat pengguna memperbaiki
    // isian atau mencoba login lagi.
    if (!_disposed) notifyListeners();
  }

  /// Menangani sesi yang dinyatakan tidak berlaku oleh server (HTTP 401).
  ///
  /// Tanpa penanganan ini, API client sudah menghapus token tetapi state
  /// Provider tetap terautentikasi sampai aplikasi dibuka ulang (GAP-2).
  void _onSessionInvalidated() {
    if (_disposed || _user == null) return;
    _user = null;
    _error = sessionExpiredMessage;
    _errorField = AuthErrorField.form;
    notifyListeners();
  }

  /// Mengubah exception menjadi pesan yang layak ditampilkan ke pengguna.
  ///
  /// `Exception.toString()` menyertakan nama kelas internal (mis.
  /// `AuthException: Invalid credentials`) sehingga pesannya tidak eksplisit
  /// bagi pengguna (GAP-1).
  String _messageForError(Object error) {
    if (error is AppException) return error.message;
    if (error is FormatException && error.message.isNotEmpty) {
      return error.message;
    }
    return _genericErrorMessage;
  }

  /// Memetakan kegagalan login ke pesan + field yang harus ditandai.
  ///
  /// Backend mengirim `code` yang stabil (`ACCOUNT_NOT_FOUND`,
  /// `INVALID_PASSWORD`, `ACCOUNT_DISABLED`). Bila `code` tidak tersedia
  /// (backend lama atau service lain), teks pesan dipakai sebagai cadangan
  /// agar pesan tetap sampai ke pengguna.
  ({String message, AuthErrorField field}) _loginFailure(Object error) {
    if (error is AuthException) {
      switch (error.code) {
        case 'ACCOUNT_NOT_FOUND':
          return (
            message: accountNotFoundMessage,
            field: AuthErrorField.identity,
          );
        case 'INVALID_PASSWORD':
          return (
            message: wrongPasswordMessage,
            field: AuthErrorField.password,
          );
        case 'ACCOUNT_DISABLED':
          return (
            message: 'Akun Anda dinonaktifkan. Hubungi admin platform.',
            field: AuthErrorField.form,
          );
      }
      final normalized = error.message.toLowerCase();
      if (normalized.contains('not found') ||
          normalized.contains('tidak ditemukan') ||
          normalized.contains('tidak dikenal')) {
        return (
          message: accountNotFoundMessage,
          field: AuthErrorField.identity,
        );
      }
      if (normalized.contains('incorrect password') ||
          normalized.contains('password salah')) {
        return (message: wrongPasswordMessage, field: AuthErrorField.password);
      }
      if (normalized.contains('invalid credentials') ||
          normalized.contains('email atau password salah') ||
          normalized.contains('kredensial')) {
        // Backend lama menggabungkan kedua kegagalan menjadi satu pesan. Karena
        // field yang salah tidak dapat dipastikan, pesan tampil sebagai banner
        // (tidak menebak salah satu field).
        return (
          message: 'Email/username atau password salah.',
          field: AuthErrorField.form,
        );
      }
      if (normalized.contains('required') || normalized.contains('wajib')) {
        return (
          message: 'Email/username dan password wajib diisi.',
          field: AuthErrorField.form,
        );
      }
      if (normalized.contains('disabled') ||
          normalized.contains('dinonaktifkan')) {
        return (message: error.message, field: AuthErrorField.form);
      }
      // Kredensial ditolak tanpa menyebut field: jangan menebak salah satu
      // field, tampilkan sebagai pesan umum agar tidak menyesatkan.
      return (message: error.message, field: AuthErrorField.form);
    }
    return (message: _messageForError(error), field: AuthErrorField.form);
  }

  void _setLoading(bool value) {
    _isLoading = value;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sessionInvalidation?.cancel();
    _sessionInvalidation = null;
    super.dispose();
  }
}
