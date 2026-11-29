/// Regresi biaya pembacaan sesi.
///
/// `ApiClient` memanggil `SessionService.readToken()` dan
/// `StaffSessionStore.readToken()` pada SETIAP request HTTP. Keduanya
/// menargetkan `flutter_secure_storage`, yaitu platform channel (Keystore di
/// Android, WebCrypto di Web) yang jauh lebih mahal daripada request jaringan
/// lokal. Test ini mengunci perilaku bahwa pembacaan berulang TIDAK menambah
/// pemanggilan platform channel, tanpa mengubah semantik sesi:
/// simpan → terbaca, hapus → null.
library;

import 'package:e_ticket_event_qr_scane/core/services/session_service.dart';
import 'package:e_ticket_event_qr_scane/core/services/staff_session_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kanal yang dipakai `flutter_secure_storage` versi MethodChannel.
const MethodChannel _secureStorageChannel = MethodChannel(
  'plugins.it_nomads.com/flutter_secure_storage',
);

/// Memasang penyimpanan palsu di memori dan menghitung pemanggilan `read`.
///
/// Nilai awal `null` meniru perangkat yang belum pernah login.
Future<int Function()> _installFakeStorage({String? initialToken}) async {
  String? stored = initialToken;
  var reads = 0;

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_secureStorageChannel, (call) async {
    switch (call.method) {
      case 'read':
        reads++;
        return stored;
      case 'write':
        stored = (call.arguments as Map)['value'] as String?;
        return null;
      case 'delete':
        stored = null;
        return null;
      case 'readAll':
        reads++;
        return stored == null
            ? <String, String>{}
            : <String, String>{'auth_token': stored!, 'staff_access_session': stored!};
      case 'deleteAll':
        stored = null;
        return null;
      case 'containsKey':
        return stored != null;
      default:
        return null;
    }
  });

  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_secureStorageChannel, null);
  });

  return () => reads;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('readToken tidak membaca secure storage pada setiap panggilan', () async {
    final reads = await _installFakeStorage(initialToken: 'token-awal');
    final session = SessionService.instance;

    // Panggilan pertama boleh membaca penyimpanan (memuat nilai tersimpan).
    expect(await session.readToken(), 'token-awal');
    final readsAfterWarmUp = reads();

    // 20 request berikutnya harus dilayani dari memori.
    for (var i = 0; i < 20; i++) {
      expect(await session.readToken(), 'token-awal');
    }

    expect(
      reads(),
      readsAfterWarmUp,
      reason: 'Pembacaan berulang tidak boleh menambah platform channel call',
    );
    expect(readsAfterWarmUp, lessThanOrEqualTo(1));
  });

  test('token baru langsung terlihat tanpa pembacaan ulang', () async {
    final reads = await _installFakeStorage();
    final session = SessionService.instance;

    await session.saveToken('token-baru');
    final readsAfterSave = reads();

    expect(await session.readToken(), 'token-baru');
    expect(reads(), readsAfterSave, reason: 'Cache harus diperbarui saat save');

    await session.clear();
    expect(await session.readToken(), isNull);
  });

  test('sesi staf dibaca sekali dan mengikuti save/clear', () async {
    final reads = await _installFakeStorage();
    final store = StaffSessionStore.instance;

    await store.clear();
    final readsAfterClear = reads();
    expect(await store.readToken(), isNull);

    await store.save(
      const StaffSession(
        token: 'staff-token',
        staffName: 'Petugas',
        eventId: 'event-1',
        eventTitle: 'Konser',
      ),
    );

    for (var i = 0; i < 10; i++) {
      expect(await store.readToken(), 'staff-token');
    }
    expect(
      reads(),
      readsAfterClear,
      reason: 'Sesi staf tidak boleh dibaca ulang dari storage per request',
    );

    await store.clear();
    expect(await store.readToken(), isNull);
  });
}
