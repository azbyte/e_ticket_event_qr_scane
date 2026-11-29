/// Regresi `AuthService.logout`.
///
/// Bug yang dijaga: `AuthProvider.restoreSession` memanggil `logout()` ketika
/// `me()` gagal (mis. instalasi baru tanpa token). Sebelumnya error 401 dari
/// `POST /auth/logout` ikut terlempar sehingga `flutter run` menampilkan
/// `Unhandled Exception: ... Not authorized, no token` saat aplikasi dibuka.
library;

import 'package:e_ticket_event_qr_scane/core/errors/app_exception.dart';
import 'package:e_ticket_event_qr_scane/core/services/session_service.dart';
import 'package:e_ticket_event_qr_scane/services/api/api_service.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Api palsu: mencatat panggilan dan selalu gagal seperti server tanpa sesi.
class _FailingApi extends ApiService {
  _FailingApi({this.error});

  final Object? error;
  final List<String> calls = <String>[];

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    calls.add(path);
    throw error ??
        const AuthException(
          'Not authorized, no token',
          statusCode: 401,
          code: 'NO_TOKEN',
        );
  }
}

/// Api palsu yang berhasil (logout normal tetap mencabut token di server).
class _SucceedingApi extends ApiService {
  final List<String> calls = <String>[];

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    calls.add(path);
    return <String, dynamic>{'success': true};
  }
}

void main() {
  setUp(() async {
    await SessionService.instance.clear();
  });

  test('logout tidak melempar saat server membalas 401', () async {
    final api = _FailingApi();
    final service = AuthService(api: api);

    // Sesi ada di server tetapi sudah tidak berlaku.
    await SessionService.instance.saveToken('token-kedaluwarsa');

    // Tidak boleh ada exception yang lolos ke pemanggil (penyebab crash saat
    // startup). Sebelum perbaikan, baris ini gagal dengan AuthException.
    await expectLater(service.logout(), completes);

    expect(api.calls, contains('/auth/logout'));
    // Sesi lokal tetap dibersihkan walau server menolak.
    expect(await SessionService.instance.readToken(), isNull);
  });

  test('logout tidak melempar saat jaringan gagal', () async {
    final service = AuthService(
      api: _FailingApi(
        error: const NetworkException('Tidak dapat terhubung ke server.'),
      ),
    );
    await SessionService.instance.saveToken('token-apa-saja');

    await expectLater(service.logout(), completes);
    expect(await SessionService.instance.readToken(), isNull);
  });

  test('tanpa token, logout tidak memanggil server', () async {
    final api = _FailingApi();
    final service = AuthService(api: api);

    await expectLater(service.logout(), completes);

    // Tidak ada sesi server yang perlu dicabut: tidak ada request tambahan.
    expect(api.calls, isEmpty);
  });

  test(
    'logout normal tetap mencabut token di server lalu menghapus sesi',
    () async {
      final api = _SucceedingApi();
      final service = AuthService(api: api);
      await SessionService.instance.saveToken('token-aktif');

      await service.logout();

      expect(api.calls, <String>['/auth/logout']);
      expect(await SessionService.instance.readToken(), isNull);
    },
  );
}
