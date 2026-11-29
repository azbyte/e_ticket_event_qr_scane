/// Layanan akses staf melalui tautan undangan + kode akses (PRD §6.2 revisi).
///
/// Semua keputusan otorisasi dilakukan backend:
///  - pratinjau undangan hanya memuat data event & nama staf (tanpa kode);
///  - `POST /api/staff-access/validate` memverifikasi kode akses ke database dan
///    menerbitkan sesi staf yang terikat pada undangan + event;
///  - sesi disimpan terpisah dari sesi akun (`StaffSessionStore`) dan dikirim
///    lewat header `X-Staff-Session` pada endpoint scanner.
library;

import '../../core/config/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/api_client.dart';
import '../../core/services/staff_session_store.dart';
import '../organizer_membership/staff_invitation_service.dart';

/// Kesalahan akses staf dengan pesan yang siap ditampilkan.
class StaffAccessException implements Exception {
  const StaffAccessException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Data undangan untuk halaman autentikasi staf (tanpa kode akses).
class StaffInvitationPreview {
  const StaffInvitationPreview({
    required this.id,
    required this.staffName,
    required this.status,
    required this.eventId,
    required this.eventTitle,
    this.eventDate,
    this.location,
    this.expiresAt,
    this.requiresNewCode = false,
  });

  final String id;
  final String staffName;
  final String status;
  final String eventId;
  final String eventTitle;
  final DateTime? eventDate;
  final String? location;
  final DateTime? expiresAt;

  /// True untuk undangan lama (email-based) yang belum punya kode akses.
  final bool requiresNewCode;

  bool get isRevoked => status.toUpperCase() == 'REVOKED';
  bool get isExpired => status.toUpperCase() == 'EXPIRED';

  factory StaffInvitationPreview.fromJson(Map<String, dynamic> json) {
    final event = Map<String, dynamic>.from(json['event'] as Map? ?? const {});
    DateTime? parse(dynamic value) =>
        value == null ? null : DateTime.tryParse(value.toString());
    return StaffInvitationPreview(
      id: (json['id'] ?? '').toString(),
      staffName: (json['staff_name'] ?? 'Staf').toString(),
      status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
      eventId: (event['id'] ?? '').toString(),
      eventTitle: (event['title'] ?? 'Event').toString(),
      eventDate: parse(event['event_date']),
      location: event['location']?.toString(),
      expiresAt: parse(json['expires_at']),
      requiresNewCode: json['requires_new_code'] == true,
    );
  }
}

/// Data event untuk halaman autentikasi staf pada tautan SATU event.
///
/// Tautan dibagikan ke seluruh staf, sehingga pratinjau ini sengaja tidak
/// memuat nama staf maupun kode akses siapa pun.
class StaffEventAccessPreview {
  const StaffEventAccessPreview({
    required this.eventId,
    required this.eventTitle,
    this.eventDate,
    this.location,
    this.activeStaffCount = 0,
  });

  final String eventId;
  final String eventTitle;
  final DateTime? eventDate;
  final String? location;

  /// Jumlah staf yang kodenya masih aktif (bukan data pribadi).
  final int activeStaffCount;

  factory StaffEventAccessPreview.fromJson(Map<String, dynamic> json) {
    DateTime? parse(dynamic value) =>
        value == null ? null : DateTime.tryParse(value.toString());
    return StaffEventAccessPreview(
      eventId: (json['id'] ?? '').toString(),
      eventTitle: (json['title'] ?? 'Event').toString(),
      eventDate: parse(json['event_date']),
      location: json['location']?.toString(),
      activeStaffCount:
          int.tryParse('${json['active_staff_count'] ?? 0}') ?? 0,
    );
  }
}

class StaffAccessService {
  /// `mockMode` dapat diinjeksi untuk pengujian. Pada `MOCK_MODE=true` kode
  /// akses divalidasi terhadap undangan demo in-memory, sehingga tautan + kode
  /// yang dibuat Organizer pada mode demo benar-benar dapat dipakai.
  StaffAccessService({
    ApiClient? client,
    StaffSessionStore? store,
    bool? mockMode,
  }) : _client = client ?? ApiClient(),
       _store = store ?? StaffSessionStore.instance,
       _useMock = mockMode ?? AppConfig.mockMode;

  final ApiClient _client;
  final StaffSessionStore _store;
  final bool _useMock;

  /// Ambil data undangan (publik). Tautan tidak memberi akses scanner.
  Future<StaffInvitationPreview> previewInvitation(String invitationId) async {
    final id = invitationId.trim();
    if (id.isEmpty) {
      throw const StaffAccessException('Tautan undangan tidak valid.');
    }
    if (_useMock) return _previewDemo(id);
    try {
      final response = await _client.get('/staff-invitations/$id');
      final invitation = Map<String, dynamic>.from(
        response['invitation'] as Map? ?? const {},
      );
      return StaffInvitationPreview.fromJson(invitation);
    } on AppException catch (error) {
      throw StaffAccessException(
        _messageFor(error),
        statusCode: error.statusCode,
      );
    }
  }

  /// Ambil data event pada tautan akses SATU event (publik).
  ///
  /// Pratinjau tidak memuat nama staf/kode akses siapa pun; staf baru
  /// teridentifikasi setelah kodenya divalidasi.
  Future<StaffEventAccessPreview> previewEvent(String eventId) async {
    final id = eventId.trim();
    if (id.isEmpty) {
      throw const StaffAccessException('Tautan akses staf tidak valid.');
    }
    if (_useMock) return _previewEventDemo(id);
    try {
      final response = await _client.get('/staff-access/event/$id');
      final event = Map<String, dynamic>.from(
        response['event'] as Map? ?? const {},
      );
      return StaffEventAccessPreview.fromJson(event);
    } on AppException catch (error) {
      throw StaffAccessException(
        _messageFor(error),
        statusCode: error.statusCode,
      );
    }
  }

  /// Validasi kode akses ke backend lalu simpan sesi staf.
  Future<StaffSession> requestAccess({
    required String invitationId,
    required String accessCode,
  }) async {
    if (_useMock) {
      return _requestAccessDemo(
        invitationId: invitationId.trim(),
        accessCode: accessCode,
      );
    }
    return _validate(<String, dynamic>{
      'invitation_id': invitationId.trim(),
      'access_code': accessCode.trim(),
    });
  }

  /// Validasi kode akses pada tautan SATU event.
  ///
  /// Backend mencari undangan dengan `event_id` + hash kode, sehingga kode milik
  /// event lain ditolak walau formatnya benar.
  Future<StaffSession> requestEventAccess({
    required String eventId,
    required String accessCode,
  }) async {
    if (_useMock) {
      return _requestEventAccessDemo(
        eventId: eventId.trim(),
        accessCode: accessCode,
      );
    }
    return _validate(<String, dynamic>{
      'event_id': eventId.trim(),
      'access_code': accessCode.trim(),
    });
  }

  /// Kirim kode akses ke backend dan simpan sesi yang diterbitkan.
  Future<StaffSession> _validate(Map<String, dynamic> body) async {
    try {
      final response = await _client.post(
        '/staff-access/validate',
        body: body,
      );
      final session = Map<String, dynamic>.from(
        response['session'] as Map? ?? const {},
      );
      final staff = Map<String, dynamic>.from(
        response['staff'] as Map? ?? const {},
      );
      final event = Map<String, dynamic>.from(
        response['event'] as Map? ?? const {},
      );
      final resolved = StaffSession(
        token: (session['token'] ?? '').toString(),
        staffName: (staff['name'] ?? 'Staf').toString(),
        eventId: (staff['event_id'] ?? event['id'] ?? '').toString(),
        eventTitle: (event['title'] ?? 'Event').toString(),
        expiresAt: DateTime.tryParse((session['expires_at'] ?? '').toString()),
      );
      if (resolved.token.isEmpty || resolved.eventId.isEmpty) {
        throw const StaffAccessException(
          'Server tidak mengembalikan sesi staf yang valid.',
        );
      }
      await _store.save(resolved);
      return resolved;
    } on AppException catch (error) {
      throw StaffAccessException(
        _messageFor(error),
        statusCode: error.statusCode,
      );
    }
  }

  /// Pulihkan sesi tersimpan (mis. setelah reload/browser dibuka kembali).
  ///
  /// Bila [verify] true, sesi diverifikasi ke backend sehingga pencabutan
  /// undangan atau berakhirnya masa berlaku langsung menutup akses.
  Future<StaffSession?> restoreSession({bool verify = true}) async {
    final stored = await _store.read();
    if (stored == null) return null;
    if (stored.isExpired) {
      await _store.clear();
      return null;
    }
    // Mode demo tidak memanggil backend; sesi tersimpan dipakai apa adanya.
    if (!verify || _useMock) return stored;
    try {
      final response = await _client.get('/staff-access/session');
      final staff = Map<String, dynamic>.from(
        response['staff'] as Map? ?? const {},
      );
      final event = Map<String, dynamic>.from(
        response['event'] as Map? ?? const {},
      );
      final refreshed = StaffSession(
        token: stored.token,
        staffName: (staff['name'] ?? stored.staffName).toString(),
        eventId: (staff['event_id'] ?? stored.eventId).toString(),
        eventTitle: (event['title'] ?? stored.eventTitle).toString(),
        expiresAt:
            DateTime.tryParse((response['expires_at'] ?? '').toString()) ??
            stored.expiresAt,
      );
      await _store.save(refreshed);
      return refreshed;
    } on AppException catch (error) {
      // Hanya penolakan otorisasi yang menghapus sesi. Gangguan jaringan/server
      // tidak boleh mengeluarkan staf yang sesinya masih berlaku — sebelumnya
      // kegagalan sesaat (atau header sesi yang salah) langsung membuat scanner
      // menampilkan "Tidak memiliki akses ke scanner" padahal kode akses benar.
      if (error.statusCode == 401 || error.statusCode == 403) {
        await _store.clear();
        return null;
      }
      return stored;
    }
  }

  /// Akhiri sesi staf (token dicabut backend, lalu dihapus dari perangkat).
  Future<void> logout() async {
    try {
      await _client.post('/staff-access/logout');
    } on AppException {
      // Token lokal tetap dihapus walau backend tidak dapat dihubungi.
    } finally {
      await _store.clear();
    }
  }

  String _messageFor(AppException error) {
    final message = error.message.trim();
    if (message.isEmpty) return 'Akses staf tidak dapat diverifikasi.';
    return message;
  }

  // ---------------------------------------------------------------------
  // Mode demo (`MOCK_MODE=true`)
  // ---------------------------------------------------------------------

  /// Pratinjau undangan dari penyimpanan demo.
  StaffInvitationPreview _previewDemo(String invitationId) {
    final store = DemoStaffInvitationStore.instance;
    final invitation = store.findById(invitationId);
    if (invitation == null) {
      throw const StaffAccessException(
        'Undangan staf tidak ditemukan atau tidak valid',
        statusCode: 404,
      );
    }
    final eventId = store.eventIdOf(invitation.id) ?? '';
    return StaffInvitationPreview(
      id: invitation.id,
      staffName: invitation.staffName,
      status: _isExpired(invitation) ? 'EXPIRED' : invitation.status,
      eventId: eventId,
      eventTitle: store.eventTitleFor(eventId),
      expiresAt: invitation.expiresAt,
      requiresNewCode: (invitation.accessCode ?? '').trim().isEmpty,
    );
  }

  /// Pratinjau event pada tautan SATU event (mode demo).
  StaffEventAccessPreview _previewEventDemo(String eventId) {
    final store = DemoStaffInvitationStore.instance;
    final rows = store.listFor(eventId);
    final active = rows
        .where(
          (row) =>
              !row.isRevoked &&
              !_isExpired(row) &&
              (row.accessCode ?? '').trim().isNotEmpty,
        )
        .length;
    return StaffEventAccessPreview(
      eventId: eventId,
      eventTitle: store.eventTitleFor(eventId),
      activeStaffCount: active,
    );
  }

  /// Validasi kode akses terhadap undangan demo, lalu simpan sesi lokal.
  ///
  /// Aturan penolakan mengikuti backend: undangan tidak dikenal (404), kode salah
  /// (401), dicabut (403), belum punya kode (409), dan kedaluwarsa (410).
  Future<StaffSession> _requestAccessDemo({
    required String invitationId,
    required String accessCode,
  }) async {
    final store = DemoStaffInvitationStore.instance;
    final invitation = store.findById(invitationId);
    if (invitation == null) {
      throw const StaffAccessException(
        'Undangan staf tidak ditemukan atau tidak valid',
        statusCode: 404,
      );
    }
    final expected = _normalizeCode(invitation.accessCode ?? '');
    if (expected.isEmpty) {
      throw const StaffAccessException(
        'Undangan ini belum memiliki kode akses. Minta Organizer membuat kode akses baru.',
        statusCode: 409,
      );
    }
    if (_normalizeCode(accessCode) != expected) {
      throw const StaffAccessException(
        'Kode akses salah. Periksa kembali kode dari Organizer.',
        statusCode: 401,
      );
    }
    return _grantDemoSession(store, invitation);
  }

  /// Validasi kode akses pada tautan SATU event (mode demo).
  ///
  /// Kode dicari di dalam event pada tautan, sehingga kode milik event lain
  /// ditolak — sama seperti pencarian `event_id` + hash di backend.
  Future<StaffSession> _requestEventAccessDemo({
    required String eventId,
    required String accessCode,
  }) async {
    final store = DemoStaffInvitationStore.instance;
    final invitation = store.findByCode(eventId, accessCode);
    if (invitation == null) {
      throw const StaffAccessException(
        'Kode akses tidak terdaftar untuk event ini. Pastikan kode berasal dari '
        'Organizer event yang tautannya Anda buka.',
        statusCode: 401,
      );
    }
    return _grantDemoSession(store, invitation);
  }

  /// Terbitkan sesi demo setelah kode terbukti cocok.
  Future<StaffSession> _grantDemoSession(
    DemoStaffInvitationStore store,
    StaffInvitation invitation,
  ) async {
    if (invitation.isRevoked) {
      throw const StaffAccessException(
        'Undangan staf ini sudah dicabut oleh Organizer',
        statusCode: 403,
      );
    }
    if (_isExpired(invitation)) {
      throw const StaffAccessException(
        'Undangan staf sudah kedaluwarsa. Minta Organizer memperbarui undangan.',
        statusCode: 410,
      );
    }
    final eventId = store.eventIdOf(invitation.id) ?? '';
    final session = StaffSession(
      token: 'demo-staff:${invitation.id}',
      staffName: invitation.staffName,
      eventId: eventId,
      eventTitle: store.eventTitleFor(eventId),
      expiresAt: DateTime.now().add(const Duration(hours: 12)),
    );
    await _store.save(session);
    return session;
  }

  /// Normalisasi kode akses seperti backend (huruf besar, alfanumerik saja).
  static String _normalizeCode(String raw) =>
      raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  /// Undangan dianggap kedaluwarsa bila statusnya `EXPIRED` **atau** tanggal
  /// berlakunya sudah lewat — sama seperti `effectiveStatus` di backend, yang
  /// tidak selalu memperbarui kolom status.
  static bool _isExpired(StaffInvitation invitation) {
    if (invitation.isExpired) return true;
    final expiresAt = invitation.expiresAt;
    return expiresAt != null && !expiresAt.isAfter(DateTime.now());
  }
}
