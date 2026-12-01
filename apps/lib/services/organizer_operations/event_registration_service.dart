/// Layanan data peserta yang berhasil mendaftar pada satu event.
///
/// Sumber data adalah backend (`GET /events/:id/registrations` dan
/// `/registrations/export`) yang membaca tabel `attendees`, `event_orders`,
/// `order_payments`, dan `ticket_types`. **Tidak ada data contoh di klien**:
/// bila server tidak dapat dihubungi, layar menampilkan pesan kegagalan dan
/// tombol coba lagi, bukan peserta palsu.
///
/// Backend mengembalikan seluruh peserta tersimpan beserta status pembayaran;
/// status tidak menghilangkan baris dari daftar atau ekspor.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/app_config.dart';
import '../../core/errors/app_exception.dart';
import '../../core/services/session_service.dart';
import '../../models/event/attendee_field_definition.dart';

/// Satu peserta yang tercatat pada event.
class EventRegistration {
  const EventRegistration({
    this.registrationSequence,
    required this.registrationNumber,
    required this.name,
    required this.email,
    this.phone,
    this.organization,
    this.customFields = const <String, dynamic>{},
    this.paymentStartedAt,
    required this.ticketType,
    required this.ticketPrice,
    required this.paymentStatus,
    this.registeredAt,
    this.paidAt,
  });

  /// Posisi pendaftaran stabil dalam event, terlepas dari status pembayaran.
  final int? registrationSequence;

  /// Nomor urut pendaftaran asli (`event_orders.order_number`).
  final String registrationNumber;
  final String name;
  final String email;
  final String? phone;
  final String? organization;
  final Map<String, dynamic> customFields;
  final String ticketType;
  final double ticketPrice;
  final DateTime? paymentStartedAt;

  /// Status pembayaran yang tersimpan di backend.
  final String paymentStatus;
  final DateTime? registeredAt;
  final DateTime? paidAt;

  bool get isPaid => paymentStatus.toUpperCase() == 'PAID';

  factory EventRegistration.fromJson(
    Map<String, dynamic> json,
  ) => EventRegistration(
    registrationSequence: (json['registration_sequence'] as num?)?.toInt(),
    registrationNumber: (json['registration_number'] ?? '-').toString().trim(),
    name: (json['name'] ?? '-').toString().trim(),
    email: (json['email'] ?? '-').toString().trim(),
    phone: (json['phone'] as String?)?.trim(),
    organization: (json['organization'] as String?)?.trim(),
    customFields: json['custom_fields'] is Map
        ? Map<String, dynamic>.from(json['custom_fields'] as Map)
        : const <String, dynamic>{},
    ticketType: (json['ticket_type'] ?? '-').toString().trim(),
    ticketPrice: (json['ticket_price'] as num? ?? 0).toDouble(),
    paymentStatus: (json['payment_status'] ?? 'PAID').toString(),
    registeredAt: DateTime.tryParse((json['registered_at'] ?? '').toString()),
    paymentStartedAt: DateTime.tryParse(
      (json['payment_started_at'] ?? '').toString(),
    ),
    paidAt: DateTime.tryParse((json['paid_at'] ?? '').toString()),
  );
}

/// Hasil satu permintaan daftar peserta.
class EventRegistrationPage {
  const EventRegistrationPage({
    required this.registrations,
    required this.totalCount,
    required this.isFreeEvent,
    this.attendeeFields = const <AttendeeFieldDefinition>[],
  });

  final List<EventRegistration> registrations;

  /// Jumlah seluruh peserta tersimpan (dasar status tombol unduh).
  final int totalCount;
  final bool isFreeEvent;
  final List<AttendeeFieldDefinition> attendeeFields;

  bool get isEmpty => totalCount == 0;
}

/// Berkas CSV siap unduh.
class EventRegistrationCsv {
  const EventRegistrationCsv({
    required this.fileName,
    required this.content,
    required this.rowCount,
  });

  final String fileName;
  final String content;
  final int rowCount;
}

class EventRegistrationService {
  EventRegistrationService({
    http.Client? client,
    Future<String?> Function()? tokenProvider,
  }) : _http = client ?? http.Client(),
       _tokenProvider = tokenProvider ?? SessionService.instance.readToken;

  final http.Client _http;

  /// Pembaca token sesi Organizer (dapat diganti pada pengujian).
  final Future<String?> Function() _tokenProvider;

  /// Daftar peserta berhasil mendaftar.
  ///
  /// [search] diteruskan ke server sehingga pencarian mencakup **seluruh**
  /// peserta event, bukan hanya baris yang sedang tampil. [limit] membatasi
  /// jumlah baris pada respons (mis. 3 untuk ringkasan di halaman detail).
  Future<EventRegistrationPage> list(
    String eventId, {
    String search = '',
    int? limit,
    String order = 'registration',
  }) async {
    final query = <String, String>{
      if (search.trim().isNotEmpty) 'search': search.trim(),
      if (limit != null && limit > 0) 'limit': '$limit',
      'order': order,
    };
    final data = await _getJson(eventId, query: query);
    final rows = (data['registrations'] as List?) ?? const <dynamic>[];
    final attendeeFields = AttendeeFieldDefinition.ensureRequiredFields(
      AttendeeFieldDefinition.listFromJson(data['attendee_fields']),
    );
    return EventRegistrationPage(
      registrations: rows
          .map(
            (row) => EventRegistration.fromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList(growable: false),
      totalCount: (data['count'] as num? ?? rows.length).toInt(),
      isFreeEvent: data['is_free_event'] == true,
      attendeeFields: attendeeFields,
    );
  }

  /// Unduh CSV **seluruh** peserta berhasil mendaftar (tanpa filter pencarian).
  ///
  /// Isi berkas disusun server dari database dengan urutan nomor pendaftaran
  /// asli, sehingga hasilnya konsisten dengan data di layar.
  Future<EventRegistrationCsv> exportCsv(String eventId) async {
    final response = await _authorizedGet(_uri(eventId, 'export'));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFor(response);
    }
    // Server mengirim nama berkas pada `Content-Disposition`; dipakai bila ada
    // agar nama berkas selalu sesuai judul event di database.
    final fileName =
        _fileNameFromHeader(response.headers['content-disposition']) ??
        'data_peserta.csv';
    final rowCount =
        int.tryParse(response.headers['x-registration-count'] ?? '') ?? 0;
    // `http` membuang BOM saat mendekode body, padahal BOM itulah yang membuat
    // Excel membaca berkas sebagai UTF-8. BOM dipasang kembali agar karakter
    // nama peserta tidak rusak saat dibuka di spreadsheet.
    var content = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (!content.startsWith('\uFEFF')) content = '\uFEFF$content';
    return EventRegistrationCsv(
      fileName: fileName,
      content: content,
      rowCount: rowCount,
    );
  }

  Future<Map<String, dynamic>> _getJson(
    String eventId, {
    Map<String, String>? query,
  }) async {
    final response = await _authorizedGet(_uri(eventId, null, query: query));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _errorFor(response);
    }
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};
  }

  Uri _uri(String eventId, String? suffix, {Map<String, String>? query}) {
    final base = Uri.parse(
      AppConfig.apiBaseUrl.endsWith('/')
          ? AppConfig.apiBaseUrl
          : '${AppConfig.apiBaseUrl}/',
    );
    final path = <String>[
      'events',
      Uri.encodeComponent(eventId),
      'registrations',
      ?suffix,
    ].join('/');
    final uri = base.resolve(path);
    return query == null || query.isEmpty
        ? uri
        : uri.replace(queryParameters: query);
  }

  Future<http.Response> _authorizedGet(Uri uri) async {
    final headers = <String, String>{'Accept': 'application/json, text/csv'};
    final token = await _tokenProvider();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    try {
      return await _http
          .get(uri, headers: headers)
          .timeout(Duration(seconds: AppConfig.receiveTimeoutSeconds));
    } catch (error) {
      throw NetworkException(
        'Tidak dapat terhubung ke server (${uri.origin}). '
        'Pastikan backend berjalan dan alamat API benar.',
        originalError: error,
      );
    }
  }

  AppException _errorFor(http.Response response) {
    var message = 'Gagal memuat data peserta (${response.statusCode}).';
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map && decoded['message'] != null) {
        final text = decoded['message'].toString().trim();
        if (text.isNotEmpty) message = text;
      }
    } catch (_) {
      // Respons bukan JSON (mis. halaman error gateway): pakai pesan umum.
    }
    if (response.statusCode == 401 || response.statusCode == 403) {
      return AuthException(message, statusCode: response.statusCode);
    }
    return NetworkException(message, statusCode: response.statusCode);
  }

  /// Ambil `filename` dari header `Content-Disposition`.
  static String? _fileNameFromHeader(String? header) {
    if (header == null || header.isEmpty) return null;
    final utf8Match = RegExp(
      r"filename\*=UTF-8''([^;]+)",
      caseSensitive: false,
    ).firstMatch(header);
    if (utf8Match != null) {
      return Uri.decodeComponent(utf8Match.group(1)!.trim());
    }
    final plain = RegExp(
      r'filename="?([^";]+)"?',
      caseSensitive: false,
    ).firstMatch(header);
    final name = plain?.group(1)?.trim();
    return (name == null || name.isEmpty) ? null : name;
  }
}
