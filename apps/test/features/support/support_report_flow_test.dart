import 'package:e_ticket_event_qr_scane/core/constants/app_constants.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/admin/screens/report_management_screen.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/support/organizer_support_screen.dart';
import 'package:e_ticket_event_qr_scane/models/report/support_report_model.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/providers/report_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_support/organizer_support_service.dart';
import 'package:e_ticket_event_qr_scane/services/report/report_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({required this.role, required this.id, required this.email});

  final String role;
  final String id;
  final String email;

  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
        'id': id,
        'name': role == 'admin' ? 'Admin Platform' : 'Organizer Satu',
        'email': email,
        'username': role,
        'role': role,
      };

  @override
  Future<void> logout() async {}
}

/// Meniru respons JSON backend PostgreSQL nyata (`reporter_id`,
/// `status_token_hash`, `OPEN`/`IN_PROGRESS`/`RESOLVED`, dan `replies`).
class _FakeSharedBackendReportService extends ReportService {
  final List<Map<String, dynamic>> _rows = <Map<String, dynamic>>[];
  int _seq = 0;

  @override
  Future<Map<String, dynamic>> createReport(Map<String, dynamic> payload) async {
    _seq += 1;
    final row = <String, dynamic>{
      'id': 'rpt-uuid-$_seq',
      'ticket_number': 'RPT-2026-$_seq',
      'status_token_hash': 'hash-tok-$_seq',
      'reporter_id': payload['user_id'] ?? 'org-uuid-1',
      'contact_email': payload['contact_email'],
      'order_reference': payload['order_reference'] ?? '',
      'category': payload['category'],
      'subject': payload['subject'],
      'description': payload['description'],
      'status': 'OPEN',
      'priority': 'MEDIUM',
      'created_at': DateTime(2026, 12, 2, 10).toIso8601String(),
      'updated_at': DateTime(2026, 12, 2, 10).toIso8601String(),
      'replies': <Map<String, dynamic>>[],
      'internal_notes': <Map<String, dynamic>>[],
      'activities': <Map<String, dynamic>>[
        {
          'id': 'act-create-$_seq',
          'report_id': 'rpt-uuid-$_seq',
          'action': 'Laporan Dibuat',
          'note': 'Laporan dukungan berhasil dibuat',
          'created_at': DateTime(2026, 12, 2, 10).toIso8601String(),
        },
      ],
    };
    _rows.insert(0, row);
    return Map<String, dynamic>.from(row);
  }

  @override
  Future<List<Map<String, dynamic>>> listReports({
    Map<String, dynamic>? query,
  }) async {
    // Pastikan filter 'all' tidak menyebabkan error seperti sebelumnya.
    final status = query?['status']?.toString().toLowerCase() ?? 'all';
    return _rows
        .where((r) {
          if (status == 'all' || status.isEmpty) return true;
          return r['status'].toString().toLowerCase() == status;
        })
        .map((r) => Map<String, dynamic>.from(r))
        .toList();
  }

  @override
  Future<Map<String, dynamic>> getReport(String reportId) async {
    final found = _rows.firstWhere((r) => r['id'] == reportId);
    return Map<String, dynamic>.from(found);
  }

  @override
  Future<Map<String, dynamic>> updateReportStatus({
    required String reportId,
    required String status,
    String? note,
    String handledBy = 'Admin Platform',
  }) async {
    final idx = _rows.indexWhere((r) => r['id'] == reportId);
    _rows[idx]['status'] = status.toUpperCase();
    _rows[idx]['handled_by'] = handledBy;
    return Map<String, dynamic>.from(_rows[idx]);
  }

  @override
  Future<Map<String, dynamic>> addReply({
    required String reportId,
    required String message,
    String senderName = 'Admin Platform',
    String senderRole = 'Admin Platform',
  }) async {
    final idx = _rows.indexWhere((r) => r['id'] == reportId);
    final replies = List<Map<String, dynamic>>.from(
      _rows[idx]['replies'] as List,
    );
    replies.add({
      'id': 'rep-${replies.length + 1}',
      'report_id': reportId,
      'sender_name': senderName,
      'sender_role': senderRole,
      'message': message,
      'created_at': DateTime(2026, 12, 2, 10, 15).toIso8601String(),
    });
    _rows[idx]['replies'] = replies;
    return Map<String, dynamic>.from(_rows[idx]);
  }
}

void main() {
  group('Alur Pusat Bantuan Organizer ↔ Admin', () {
    test('SupportReportModel memetakan reporter_id, status_token_hash, dan 3 status dengan benar', () {
      final model = SupportReportModel.fromJson({
        'id': 'rpt-1',
        'reporter_id': 'org-99',
        'status_token_hash': 'tok-hash-99',
        'category': 'EVENT',
        'subject': 'Kendala Publish',
        'description': 'Event tidak muncul',
        'status': 'IN_PROGRESS',
        'priority': 'HIGH',
        'ticket_number': 'RPT-2026-99',
        'created_at': '2026-12-02T10:00:00Z',
        'replies': [
          {
            'id': 'rep-1',
            'report_id': 'rpt-1',
            'sender_name': 'Admin Platform',
            'sender_role': 'Admin Platform',
            'message': 'Sedang kami cek.',
            'created_at': '2026-12-02T10:05:00Z',
          },
        ],
      });

      expect(model.userId, 'org-99');
      expect(model.statusToken, 'tok-hash-99');
      expect(model.status, AppConstants.reportStatusInProgress);
      expect(ReportStatusMeta.of(model.status).label, 'Sedang Ditinjau');
      expect(model.replies.length, 1);
      expect(model.replies.first.message, 'Sedang kami cek.');

      expect(ReportStatusMeta.of('open').label, 'Menunggu');
      expect(ReportStatusMeta.of('resolved').label, 'Selesai');
    });

    testWidgets(
      'Organizer mengirim laporan -> muncul di Laporan Saya -> Admin membalas & ubah status -> komentar & status tampil di Organizer',
      (tester) async {
        final sharedBackend = _FakeSharedBackendReportService();
        final orgSupportService = OrganizerSupportService(
          reportService: sharedBackend,
        );
        final orgAuth = AuthProvider(
          _FakeAuthService(
            role: 'organizer',
            id: 'org-uuid-1',
            email: 'org@example.com',
          ),
        );
        await orgAuth.restoreSession();

        // 1. Organizer membuat & mengirim tiket laporan.
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>.value(
            value: orgAuth,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: OrganizerSupportScreen(
                initialTab: 2,
                supportService: orgSupportService,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Subjek Keluhan *'),
          'Gagal unduh daftar peserta',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Rincian Penjelasan *'),
          'Tombol ekspor CSV tidak merespons di halaman detail event.',
        );
        await tester.tap(find.text('Kirim Tiket Laporan'));
        await tester.pumpAndSettle();

        // Muncul langsung di tab Laporan Saya dengan status Menunggu.
        expect(find.text('RPT-2026-1'), findsOneWidget);
        expect(find.text('Gagal unduh daftar peserta'), findsOneWidget);
        expect(find.text('Menunggu'), findsOneWidget);
        expect(
          find.textContaining('belum ditinjau oleh Admin'),
          findsOneWidget,
        );

        // 2. Admin membuka Pusat Bantuan -> melihat laporan Organizer -> membalas & ubah status.
        final adminProvider = ReportProvider(reportService: sharedBackend);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: ReportManagementScreen(reportProvider: adminProvider),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('RPT-2026-1'), findsOneWidget);
        expect(find.text('Gagal unduh daftar peserta'), findsOneWidget);
        expect(find.text('Menunggu'), findsOneWidget);

        await tester.tap(find.text('Detail & Tindak Lanjut'));
        await tester.pumpAndSettle();

        // Ubah status dari Menunggu -> Sedang Ditinjau.
        await tester.tap(find.text('Menunggu').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sedang Ditinjau').last);
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Admin sudah membaca laporan'),
          findsWidgets,
        );

        // Kirim balasan teks/komentar dari Admin.
        await tester.enterText(
          find.widgetWithText(TextField, 'Tulis balasan publik ke pelapor...'),
          'Tim teknis sedang memperbaiki fitur ekspor tersebut.',
        );
        await tester.tap(find.text('Kirim'));
        await tester.pumpAndSettle();

        expect(
          find.text('Tim teknis sedang memperbaiki fitur ekspor tersebut.'),
          findsOneWidget,
        );

        // Ubah status ke Selesai.
        await tester.tap(find.text('Sedang Ditinjau').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Selesai').last);
        await tester.pumpAndSettle();

        // 3. Organizer membuka kembali Laporan Saya -> status Selesai & komentar Admin tampil di bawah aduan.
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>.value(
            value: orgAuth,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: OrganizerSupportScreen(
                initialTab: 1,
                supportService: orgSupportService,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Selesai'), findsOneWidget);
        expect(
          find.textContaining('laporan dinyatakan selesai'),
          findsOneWidget,
        );
        expect(find.text('Respon Admin'), findsOneWidget);
        expect(
          find.text('Tim teknis sedang memperbaiki fitur ekspor tersebut.'),
          findsOneWidget,
        );
      },
    );
  });
}
