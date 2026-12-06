import '../../core/errors/app_exception.dart';
import '../../core/config/app_config.dart';
import '../../core/services/session_service.dart';
import '../../models/user/user_role.dart';
import '../api/api_service.dart';

class _DemoAccount {
  const _DemoAccount({
    required this.username,
    required this.email,
    required this.name,
    required this.role,
  });

  final String username;
  final String email;
  final String name;
  final UserRole role;
}

class AuthService {
  /// [api] dapat diinjeksi untuk pengujian (mis. memaksa respons 401 saat
  /// logout). Default memakai klien HTTP aplikasi.
  AuthService({ApiService? api}) : _api = api ?? ApiService();

  final ApiService _api;
  final SessionService _session = SessionService.instance;

  // Persona demo hanya untuk mode mock eksplisit (`MOCK_MODE=true`). Tidak ada
  // password yang disimpan di source code: akun Admin yang sebenarnya dibuat di
  // tabel `profiles` lewat `npm run admin:provision` dan login memakai API.
  static const List<_DemoAccount> _demoAccounts = [
    _DemoAccount(
      username: 'admin',
      email: 'admin@event.com',
      name: 'Super Admin',
      role: UserRole.admin,
    ),
    _DemoAccount(
      username: 'organizer',
      email: 'organizer@event.com',
      name: 'Event Organizer',
      role: UserRole.organizer,
    ),
  ];

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    // `false` = sesi hanya berlaku selama aplikasi berjalan (opsi "Tetap
    // masuk" tidak dicentang).
    bool persistSession = true,
  }) async {
    if (AppConfig.mockMode) {
      // Mode demo bukan batas keamanan: persona dipilih dari identitas dan tidak
      // ada password tersimpan di source code karena tidak ada akun database.
      // Login Admin yang sebenarnya selalu memakai backend (MOCK_MODE=false).
      final identity = email.trim().toLowerCase();
      for (final account in _demoAccounts) {
        if (identity == account.email || identity == account.username) {
          // Mode demo tetap memverifikasi password agar alur "password salah"
          // dapat diuji. Nilainya bukan kredensial produksi (lihat
          // [AppConfig.demoPassword]).
          if (password != AppConfig.demoPassword) {
            throw const AuthException(
              'Incorrect password',
              statusCode: 401,
              code: 'INVALID_PASSWORD',
            );
          }
          final user = _demoUser(account);
          await _session.saveToken(
            'demo:${account.role.name}',
            persist: persistSession,
          );
          return user;
        }
      }
      throw const AuthException(
        'Account not found',
        statusCode: 401,
        code: 'ACCOUNT_NOT_FOUND',
      );
    }
    final response = await _api.post(
      '/auth/login',
      body: {
        if (email.contains('@'))
          'email': email.trim()
        else
          'username': email.trim(),
        'password': password,
      },
    );
    final token = response['token'] as String?;
    if (token == null || token.isEmpty) {
      throw const FormatException('Token autentikasi tidak ditemukan.');
    }
    await _session.saveToken(token, persist: persistSession);
    return Map<String, dynamic>.from(response['user'] as Map);
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    if (AppConfig.mockMode) {
      throw const FormatException(
        'Pendaftaran tidak tersedia dalam mode demo.',
      );
    }
    final response = await _api.post(
      '/auth/register',
      body: {'name': name.trim(), 'email': email.trim(), 'password': password},
    );
    final token = response['token'] as String?;
    if (token == null || token.isEmpty) {
      throw const FormatException('Token autentikasi tidak ditemukan.');
    }
    await _session.saveToken(token);
    return Map<String, dynamic>.from(response['user'] as Map);
  }

  Future<Map<String, dynamic>> me() async {
    if (AppConfig.mockMode) {
      final token = await _session.readToken();
      for (final account in _demoAccounts) {
        if (token == 'demo:${account.role.name}') {
          final profileName = await _session.readProfileName();
          return _demoUser(account, name: profileName);
        }
      }
      throw const FormatException('Sesi demo tidak ditemukan.');
    }
    final response = await _api.get('/auth/me');
    return Map<String, dynamic>.from(response['user'] as Map);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String name,
    String? username,
  }) async {
    final trimmedUsername = username?.trim();
    if (AppConfig.mockMode) {
      final token = await _session.readToken();
      for (final account in _demoAccounts) {
        if (token == 'demo:${account.role.name}') {
          await _session.saveProfileName(name.trim());
          return _demoUser(
            account,
            name: name.trim(),
            username: trimmedUsername?.toLowerCase(),
          );
        }
      }
      throw const FormatException('Sesi demo tidak ditemukan.');
    }
    final payload = <String, dynamic>{'name': name.trim()};
    // Username hanya dikirim bila pemanggil menyertakannya, sehingga pemanggil
    // lama (mis. layar yang belum punya kolom username) tetap kompatibel.
    if (trimmedUsername != null) {
      payload['username'] = trimmedUsername.toLowerCase();
    }
    final response = await _api.put('/auth/me', body: payload);
    return Map<String, dynamic>.from(response['user'] as Map);
  }

  /// Mengakhiri sesi.
  ///
  /// Pencabutan token di server bersifat *best-effort*: bila token sudah tidak
  /// berlaku (401), server tidak dapat dihubungi, atau permintaan gagal karena
  /// sebab lain, sesi lokal tetap dihapus dan pemanggil **tidak** menerima
  /// exception.
  ///
  /// Penting untuk `AuthProvider.restoreSession`: pada instalasi baru (belum
  /// ada token) `me()` gagal lalu `logout()` dipanggil. Sebelumnya error 401
  /// dari `/auth/logout` ikut terlempar sehingga muncul
  /// `Unhandled Exception: ... Not authorized, no token` saat aplikasi dibuka.
  /// Permintaan ke server juga dilewati bila tidak ada token, karena tidak ada
  /// sesi server yang perlu dicabut (menghindari jeda tambahan saat offline).
  Future<void> logout() async {
    if (AppConfig.mockMode) {
      await _session.clear();
      return;
    }
    try {
      final token = await _session.readToken();
      if (token != null && token.isNotEmpty) {
        await _api.post('/auth/logout');
      }
    } catch (_) {
      // Diabaikan dengan sengaja: sesi lokal tetap harus terhapus.
    } finally {
      await _session.clear();
    }
  }

  Map<String, dynamic> _demoUser(
    _DemoAccount account, {
    String? name,
    String? username,
  }) => {
    'id': 'demo-${account.role.name}',
    'username': username ?? account.username,
    'email': account.email,
    'name': name ?? account.name,
    'role': account.role.name,
    'email_verified': true,
  };
}
