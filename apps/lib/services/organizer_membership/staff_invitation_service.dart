/// Layanan undangan staf berbasis nama + kode akses (sisi Organizer).
///
/// Kode akses dibuat backend dan hanya dapat dilihat Organizer pemilik event
/// (endpoint dilindungi JWT + kepemilikan event). Frontend tidak pernah membuat
/// kode sendiri dan tidak menyimpan kode sebagai sumber kebenaran.
///
/// Pada `MOCK_MODE=true` layanan ini memakai [DemoStaffInvitationStore]
/// (in-memory) mengikuti pola layanan lain di proyek, sehingga alur undang staf
/// dapat didemokan tanpa backend. Mode API tetap menjadi default.
library;

import 'dart:math' as math;

import '../../core/config/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../api/api_service.dart';

/// Satu undangan staf pada sebuah event.
class StaffInvitation {
  const StaffInvitation({
    required this.id,
    required this.staffName,
    required this.status,
    required this.permissions,
    this.eventId = '',
    this.accessCode,
    this.inviteUrl,
    this.expiresAt,
    this.acceptedAt,
    this.isLegacy = false,
  });

  final String id;

  /// Event pemilik undangan. Dipakai untuk menyusun tautan akses SATU event.
  final String eventId;
  final String staffName;
  final String status;
  final List<String> permissions;

  /// Kode akses yang dapat dibagikan (null bila ciphertext tidak terbaca).
  final String? accessCode;
  final String? inviteUrl;
  final DateTime? expiresAt;
  final DateTime? acceptedAt;

  /// Undangan email lama yang belum memiliki nama/kode akses.
  final bool isLegacy;

  bool get isRevoked => status.toUpperCase() == 'REVOKED';
  bool get isExpired => status.toUpperCase() == 'EXPIRED';
  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isAccepted => status.toUpperCase() == 'ACCEPTED';

  /// Undangan yang masih dapat dipakai staf untuk masuk.
  bool get isActive => (isPending || isAccepted) && !isExpired;

  /// Salinan dengan sebagian nilai diganti; `null` berarti nilai lama dipakai.
  StaffInvitation copyWith({
    String? staffName,
    String? status,
    List<String>? permissions,
    String? accessCode,
    String? inviteUrl,
    DateTime? expiresAt,
    DateTime? acceptedAt,
  }) => StaffInvitation(
    id: id,
    eventId: eventId,
    staffName: staffName ?? this.staffName,
    status: status ?? this.status,
    permissions: permissions ?? this.permissions,
    accessCode: accessCode ?? this.accessCode,
    inviteUrl: inviteUrl ?? this.inviteUrl,
    expiresAt: expiresAt ?? this.expiresAt,
    acceptedAt: acceptedAt ?? this.acceptedAt,
    isLegacy: isLegacy,
  );

  factory StaffInvitation.fromJson(Map<String, dynamic> json) =>
      StaffInvitation(
        id: (json['id'] ?? '').toString(),
        eventId: (json['event_id'] ?? '').toString(),
        staffName: (json['staff_name'] ?? 'Staf').toString(),
        status: (json['status'] ?? 'PENDING').toString().toUpperCase(),
        permissions: (json['permissions'] as List? ?? const [])
            .map((value) => value.toString())
            .toList(),
        accessCode: (json['access_code'] as String?)?.trim().isEmpty == true
            ? null
            : json['access_code']?.toString(),
        inviteUrl: (json['invite_url'] as String?)?.trim().isEmpty == true
            ? null
            : json['invite_url']?.toString(),
        expiresAt: DateTime.tryParse((json['expires_at'] ?? '').toString()),
        acceptedAt: DateTime.tryParse((json['accepted_at'] ?? '').toString()),
        isLegacy: json['is_legacy'] == true,
      );
}

/// Penyimpanan undangan staf untuk mode demo (`MOCK_MODE=true`).
///
/// Backend tidak dipanggil pada mode demo, sehingga undangan yang baru dibuat
/// harus tetap terlihat saat daftar dimuat ulang (mis. setelah dialog ditutup).
/// Data hanya hidup selama aplikasi berjalan dan tidak pernah dipakai pada mode
/// API. Kode akses di sini bukan kredensial sungguhan; otorisasi tetap
/// sepenuhnya milik backend pada mode API.
class DemoStaffInvitationStore {
  DemoStaffInvitationStore._();

  static final DemoStaffInvitationStore instance = DemoStaffInvitationStore._();

  /// Alfabet sama dengan backend: tanpa 0/O/1/I/L agar mudah dibaca ulang.
  static const String _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const int _codeLength = 8;

  final math.Random _random = math.Random.secure();
  final Map<String, List<StaffInvitation>> _byEvent =
      <String, List<StaffInvitation>>{};
  final Map<String, String> _eventTitleByEvent = <String, String>{};
  final Map<String, String> _eventIdByInvitation = <String, String>{};
  int _sequence = 0;

  /// Id undangan demo yang unik dalam satu proses (tanpa server).
  String nextInvitationId() {
    _sequence += 1;
    return 'demo-staff-$_sequence-${DateTime.now().millisecondsSinceEpoch}';
  }

  /// Simpan judul event agar halaman akses staf dapat menampilkannya.
  void rememberEventTitle(String eventId, String title) {
    final id = eventId.trim();
    final value = title.trim();
    if (id.isEmpty || value.isEmpty) return;
    _eventTitleByEvent[id] = value;
  }

  String eventTitleFor(String eventId) =>
      _eventTitleByEvent[eventId.trim()] ?? 'Event';

  /// Event pemilik undangan; `null` bila undangan tidak dikenal.
  String? eventIdOf(String invitationId) =>
      _eventIdByInvitation[invitationId.trim()];

  List<StaffInvitation> listFor(String eventId) =>
      List<StaffInvitation>.unmodifiable(
        _byEvent[eventId.trim()] ?? const <StaffInvitation>[],
      );

  StaffInvitation? findById(String invitationId) {
    final id = invitationId.trim();
    if (id.isEmpty) return null;
    final eventId = _eventIdByInvitation[id];
    if (eventId == null) return null;
    for (final invitation in _byEvent[eventId] ?? const <StaffInvitation>[]) {
      if (invitation.id == id) return invitation;
    }
    return null;
  }

  /// Cari undangan berdasarkan kode akses **di dalam satu event**.
  ///
  /// Meniru `WHERE event_id = $1 AND access_code_hash = $2` di backend: kode
  /// milik event lain tidak pernah cocok walaupun formatnya sama.
  StaffInvitation? findByCode(String eventId, String code) {
    final normalized = code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (normalized.isEmpty) return null;
    for (final invitation in _byEvent[eventId.trim()] ?? const <StaffInvitation>[]) {
      final candidate = (invitation.accessCode ?? '')
          .toUpperCase()
          .replaceAll(RegExp('[^A-Z0-9]'), '');
      if (candidate.isNotEmpty && candidate == normalized) return invitation;
    }
    return null;
  }

  /// Tambah atau ganti undangan pada event pemiliknya.
  void put(String eventId, StaffInvitation invitation) {
    final id = eventId.trim();
    if (id.isEmpty) return;
    final rows = _byEvent.putIfAbsent(id, () => <StaffInvitation>[]);
    final index = rows.indexWhere((row) => row.id == invitation.id);
    if (index >= 0) {
      rows[index] = invitation;
    } else {
      rows.insert(0, invitation);
    }
    _eventIdByInvitation[invitation.id] = id;
  }

  /// Kode akses 8 karakter diformat `XXXX-XXXX` seperti backend.
  String generateAccessCode() {
    final buffer = StringBuffer();
    for (var index = 0; index < _codeLength; index += 1) {
      buffer.write(_alphabet[_random.nextInt(_alphabet.length)]);
    }
    final raw = buffer.toString();
    return '${raw.substring(0, 4)}-${raw.substring(4)}';
  }

  /// Bersihkan seluruh data demo (dipakai pengujian).
  void clear() {
    _byEvent.clear();
    _eventTitleByEvent.clear();
    _eventIdByInvitation.clear();
  }
}

class StaffInvitationService {
  /// `api`/`mockMode` dapat diinjeksi untuk pengujian. Default memakai API
  /// backend; data demo hanya aktif bila `MOCK_MODE=true`.
  StaffInvitationService({ApiService? api, bool? mockMode})
    : _api = api ?? ApiService(),
      _useMock = mockMode ?? AppConfig.mockMode;

  final ApiService _api;
  final bool _useMock;

  /// Buat undangan baru; respons memuat kode akses yang siap dibagikan.
  ///
  /// [eventTitle] hanya dipakai mode demo agar halaman akses staf dapat
  /// menampilkan nama event; mode API mengambil judul dari server.
  Future<StaffInvitation> create({
    required String eventId,
    required String name,
    Iterable<String>? permissions,
    int expiryDays = 7,
    String? eventTitle,
  }) async {
    final trimmedName = name.trim();
    if (_useMock) {
      return _createDemo(
        eventId: eventId,
        name: trimmedName,
        expiryDays: expiryDays,
        eventTitle: eventTitle,
      );
    }
    final response = await _api.post(
      '/events/$eventId/staff-invitations',
      body: <String, dynamic>{
        'name': trimmedName,
        if (permissions != null) 'permissions': permissions.toList(),
        'expiryDays': expiryDays,
      },
    );
    return _fromJson(response['invitation']);
  }

  /// Daftar undangan staf pada event (kode akses ikut ditampilkan).
  Future<List<StaffInvitation>> list(String eventId) async {
    if (_useMock) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      return DemoStaffInvitationStore.instance.listFor(eventId);
    }
    final response = await _api.get('/events/$eventId/staff-invitations');
    final rows = (response['invitations'] as List?) ?? const [];
    return rows
        .map(
          (row) =>
              StaffInvitation.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .map(_withResolvedInviteUrl)
        .toList();
  }

  /// Terbitkan kode akses baru (kode lama langsung tidak berlaku).
  ///
  /// [name] opsional untuk memperbarui nama staf sekaligus, dipakai saat
  /// memigrasikan undangan email lama yang belum memiliki nama.
  Future<StaffInvitation> regenerate({
    required String eventId,
    required String invitationId,
    String? name,
    int expiryDays = 7,
  }) async {
    final trimmedName = name?.trim() ?? '';
    if (_useMock) {
      final store = DemoStaffInvitationStore.instance;
      final existing = store.findById(invitationId);
      if (existing == null) {
        throw const NotFoundException('Undangan staf tidak ditemukan.');
      }
      final updated = existing.copyWith(
        staffName: trimmedName.isEmpty ? null : trimmedName,
        status: 'PENDING',
        accessCode: store.generateAccessCode(),
        expiresAt: DateTime.now().add(Duration(days: expiryDays)),
      );
      store.put(eventId, updated);
      return updated;
    }
    final response = await _api.post(
      '/events/$eventId/staff-invitations/$invitationId/regenerate',
      body: <String, dynamic>{
        'expiryDays': expiryDays,
        if (trimmedName.isNotEmpty) 'name': trimmedName,
      },
    );
    return _fromJson(response['invitation']);
  }

  /// Cabut undangan; sesi staf yang masih aktif langsung ditolak backend.
  Future<void> revoke({
    required String eventId,
    required String invitationId,
  }) async {
    if (_useMock) {
      final store = DemoStaffInvitationStore.instance;
      final existing = store.findById(invitationId);
      if (existing == null) {
        throw const NotFoundException('Undangan staf tidak ditemukan.');
      }
      store.put(eventId, existing.copyWith(status: 'REVOKED'));
      return;
    }
    await _api.delete('/events/$eventId/staff-invitations/$invitationId');
  }

  /// Undangan demo: dibuat lokal karena mode demo tidak memanggil backend.
  Future<StaffInvitation> _createDemo({
    required String eventId,
    required String name,
    required int expiryDays,
    String? eventTitle,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final store = DemoStaffInvitationStore.instance;
    if (eventTitle != null) store.rememberEventTitle(eventId, eventTitle);
    final id = store.nextInvitationId();
    final invitation = StaffInvitation(
      id: id,
      eventId: eventId,
      staffName: name,
      status: 'PENDING',
      // Izin bawaan sama dengan yang ditetapkan backend.
      permissions: const <String>[
        'VIEW_EVENT',
        'SCAN_TICKET',
        'CHECK_IN_TICKET',
      ],
      accessCode: store.generateAccessCode(),
      // Tautan akses per event (bukan per staf): semua staf event ini berbagi
      // tautan yang sama dan masuk dengan kode akses masing-masing.
      inviteUrl: '${AppConfig.demoAppOrigin}/staff-access/event/$eventId',
      expiresAt: DateTime.now().add(Duration(days: expiryDays)),
    );
    store.put(eventId, invitation);
    return invitation;
  }

  StaffInvitation _fromJson(dynamic raw) => _withResolvedInviteUrl(
    StaffInvitation.fromJson(
      Map<String, dynamic>.from(raw as Map? ?? const <String, dynamic>{}),
    ),
  );

  /// Ganti tautan server dengan tautan aplikasi yang benar-benar dapat dibuka.
  ///
  /// Tautan akses staf bersifat PER EVENT: seluruh staf event memakai tautan yang
  /// sama, sehingga yang dipakai adalah `event_id` (bukan id undangan).
  StaffInvitation _withResolvedInviteUrl(StaffInvitation invitation) {
    final eventId = invitation.eventId.trim().isEmpty
        ? invitation.id
        : invitation.eventId;
    final resolved = AppConfig.publicStaffEventAccessUrl(
      eventId,
      serverUrl: invitation.inviteUrl,
    );
    return resolved == null
        ? invitation
        : invitation.copyWith(inviteUrl: resolved);
  }
}
