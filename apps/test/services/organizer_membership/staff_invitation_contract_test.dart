/// Kontrak Flutter ↔ backend untuk undangan staf.
///
/// Payload di bawah adalah **respons nyata** dari backend + database Supabase
/// (diambil dari `POST/GET /api/events/:id/staff-invitations`), sehingga tes ini
/// gagal bila bentuk respons backend berubah dan aplikasi tidak lagi dapat
/// menampilkan nama staf, kode akses, atau tautan undangan.
library;

import 'dart:convert';

import 'package:e_ticket_event_qr_scane/core/config/app_config.dart';
import 'package:e_ticket_event_qr_scane/services/api/api_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_membership/staff_invitation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Respons nyata: pembuatan undangan staf (201).
const String _realCreateBody =
    '{"success":true,"message":"Undangan staf dibuat. Bagikan tautan dan kode '
    'akses kepada staf.","invitation":{"id":"4d397b6e-1ccd-4647-837b-21af4dbeef81",'
    '"event_id":"bc6fc0b8-7c2d-40de-a79b-0eff3a815aa3","staff_name":"Staf Fixture",'
    '"status":"PENDING","permissions":["VIEW_EVENT","SCAN_TICKET",'
    '"CHECK_IN_TICKET"],"expires_at":"2026-12-06T04:12:31.543Z","accepted_at":null,'
    '"revoked_at":null,"created_at":"2026-11-29T04:12:32.148Z",'
    '"has_access_code":true,"is_legacy":false,"access_code":"MKFY-6FAC",'
    '"access_code_masked":"****-**AC",'
    '"invite_url":"http://localhost:5000/staff-access/'
    '4d397b6e-1ccd-4647-837b-21af4dbeef81"}}';

/// Respons nyata: daftar undangan staf (200).
const String _realListBody =
    '{"success":true,"count":1,"invitations":[{"id":'
    '"4d397b6e-1ccd-4647-837b-21af4dbeef81","event_id":'
    '"bc6fc0b8-7c2d-40de-a79b-0eff3a815aa3","staff_name":"Staf Fixture",'
    '"status":"PENDING","permissions":["VIEW_EVENT","SCAN_TICKET",'
    '"CHECK_IN_TICKET"],"expires_at":"2026-12-06T04:12:31.543Z","accepted_at":null,'
    '"revoked_at":null,"created_at":"2026-11-29T04:12:32.148Z",'
    '"has_access_code":true,"is_legacy":false,"access_code":"MKFY-6FAC",'
    '"access_code_masked":"****-**AC",'
    '"invite_url":"http://localhost:5000/staff-access/'
    '4d397b6e-1ccd-4647-837b-21af4dbeef81"}]}';

/// ApiService palsu: mengembalikan payload nyata tanpa jaringan.
class _PayloadApi extends ApiService {
  _PayloadApi(this.body, {this.status = 200});

  final String body;
  final int status;
  final List<String> paths = <String>[];
  final List<Map<String, dynamic>?> bodies = <Map<String, dynamic>?>[];

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    paths.add('GET $path');
    return _decode();
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    paths.add('POST $path');
    bodies.add(body is Map ? Map<String, dynamic>.from(body) : null);
    return _decode();
  }

  Map<String, dynamic> _decode() {
    if (status >= 400) {
      throw http.ClientException('HTTP $status');
    }
    return jsonDecode(body) as Map<String, dynamic>;
  }
}

void main() {
  test('create() memetakan respons backend nyata', () async {
    final api = _PayloadApi(_realCreateBody, status: 201);
    final service = StaffInvitationService(api: api, mockMode: false);

    final created = await service.create(
      eventId: 'bc6fc0b8-7c2d-40de-a79b-0eff3a815aa3',
      name: 'Staf Fixture',
    );

    expect(
      api.paths,
      contains(
        'POST /events/bc6fc0b8-7c2d-40de-a79b-0eff3a815aa3/staff-invitations',
      ),
    );
    expect(api.bodies.single?['name'], 'Staf Fixture');

    // Data yang dipakai UI: nama, kode akses, status, izin, masa berlaku.
    expect(created.id, '4d397b6e-1ccd-4647-837b-21af4dbeef81');
    expect(created.staffName, 'Staf Fixture');
    expect(created.accessCode, 'MKFY-6FAC');
    expect(created.status, 'PENDING');
    expect(created.isPending, isTrue);
    expect(created.permissions, contains('SCAN_TICKET'));
    expect(created.expiresAt, isNotNull);
    expect(created.isLegacy, isFalse);
  });

  test('list() memetakan daftar staf dari backend nyata', () async {
    final api = _PayloadApi(_realListBody);
    final service = StaffInvitationService(api: api, mockMode: false);

    final staff = await service.list('bc6fc0b8-7c2d-40de-a79b-0eff3a815aa3');

    expect(
      api.paths.single,
      'GET /events/bc6fc0b8-7c2d-40de-a79b-0eff3a815aa3/staff-invitations',
    );
    expect(staff, hasLength(1));
    expect(staff.single.staffName, 'Staf Fixture');
    expect(staff.single.accessCode, 'MKFY-6FAC');
  });

  test('tautan undangan diarahkan ke aplikasi, bukan host API', () async {
    // Backend mengirim `http://localhost:5000/...` (host API). Klien wajib
    // memakai origin aplikasi agar tautan dapat dibuka staf di browser.
    final api = _PayloadApi(_realListBody);
    final service = StaffInvitationService(api: api, mockMode: false);
    final staff = await service.list('bc6fc0b8-7c2d-40de-a79b-0eff3a815aa3');

    final expected = AppConfig.publicStaffAccessUrl(
      staff.single.id,
      serverUrl: 'http://localhost:5000/staff-access/${staff.single.id}',
    );
    expect(staff.single.inviteUrl, expected);
    expect(
      staff.single.inviteUrl,
      contains('/staff-access/${staff.single.id}'),
    );
    // Tidak pernah membiarkan tautan menunjuk ke host API bila origin aplikasi
    // tersedia (pada Web origin aplikasi selalu diketahui).
    if (AppConfig.publicAppOrigin != null) {
      expect(staff.single.inviteUrl, startsWith(AppConfig.publicAppOrigin!));
    }
  });
}
