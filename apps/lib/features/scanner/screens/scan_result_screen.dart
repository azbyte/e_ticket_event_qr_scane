/// Scan result screen — verification result and status details (PRD sections 4.5, 6.3).
library;

import 'package:flutter/material.dart';

import '../../check_in/screens/check_in_history_screen.dart';
import '../../../core/theme/app_theme.dart';

class ScanResultScreen extends StatelessWidget {
  const ScanResultScreen({super.key, required this.result});

  final Map<String, dynamic> result;

  @override
  Widget build(BuildContext context) {
    final rawStatus = (result['status'] as String? ?? 'invalid').toLowerCase();
    final isAlreadyUsed =
        rawStatus == 'already_checked_in' || rawStatus == 'already_used';
    final isOffline =
        rawStatus == 'queued_offline' || result['is_offline'] == true;

    Color headerColor;
    IconData headerIcon;
    String statusTitle;
    String statusSubtitle;

    if (rawStatus == 'valid') {
      headerColor = Colors.green;
      headerIcon = Icons.check_circle_outline;
      statusTitle = 'CHECK-IN BERHASIL';
      statusSubtitle = 'Tiket valid dan kehadiran berhasil diverifikasi.';
    } else if (rawStatus == 'queued_offline') {
      headerColor = const Color(0xFF1E1E1E);
      headerIcon = Icons.cloud_queue;
      statusTitle = 'TERSINKRON OFFLINE';
      statusSubtitle =
          'Check-in disimpan secara lokal. Sinkronkan ketika online.';
    } else if (isAlreadyUsed) {
      headerColor = Colors.amber.shade800;
      headerIcon = Icons.warning_amber_rounded;
      statusTitle = 'TIKET SUDAH DIGUNAKAN';
      statusSubtitle =
          'Pencegahan Check-in Ganda: Tiket ini telah dipakai sebelumnya.';
    } else if (rawStatus == 'wrong_event') {
      headerColor = Colors.orange;
      headerIcon = Icons.wrong_location_outlined;
      statusTitle = 'EVENT TIDAK SESUAI';
      statusSubtitle =
          result['message'] as String? ??
          'Tiket tidak berlaku untuk event ini.';
    } else if (rawStatus == 'payment_required') {
      headerColor = Colors.deepOrange;
      headerIcon = Icons.payment_outlined;
      statusTitle = 'PEMBAYARAN BELUM LUNAS';
      statusSubtitle =
          result['message'] as String? ??
          'Pembayaran belum terkonfirmasi. Tiket belum dapat check-in.';
    } else if (rawStatus == 'cancelled') {
      headerColor = Colors.red;
      headerIcon = Icons.block;
      statusTitle = 'TIKET DIBATALKAN';
      statusSubtitle =
          result['message'] as String? ?? 'Tiket ini telah dibatalkan.';
    } else if (rawStatus == 'revoked') {
      headerColor = Colors.red;
      headerIcon = Icons.remove_circle_outline;
      statusTitle = 'TIKET DICABUT';
      statusSubtitle =
          result['message'] as String? ??
          'Tiket telah dicabut oleh penyelenggara.';
    } else {
      headerColor = Colors.red;
      headerIcon = Icons.cancel_outlined;
      statusTitle = 'TIKET TIDAK VALID';
      statusSubtitle =
          result['message'] as String? ??
          'Barcode atau kode tiket tidak dikenali.';
    }

    final ticketData = (result['ticket'] as Map<String, dynamic>?) ?? {};
    final attendeeName =
        ticketData['attendee_name'] as String? ?? 'Tidak diketahui';
    final attendeeEmail = ticketData['attendee_email'] as String? ?? '-';
    final ticketCode =
        ticketData['ticket_code'] as String? ??
        ticketData['token'] as String? ??
        ticketData['id'] as String? ??
        '-';
    final ticketType =
        ticketData['ticket_type'] as String? ??
        ticketData['ticket_type_name'] as String? ??
        'General Admission';
    final eventTitle = _resolveEventTitle(result, ticketData);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Pemindaian'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Header Banner
            Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: headerColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: headerColor, width: 2),
              ),
              child: Column(
                children: [
                  Icon(headerIcon, size: 72, color: headerColor),
                  const SizedBox(height: 12),
                  Text(
                    statusTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizePageTitle,
                      fontWeight: FontWeight.w600,
                      color: headerColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    statusSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeBody,
                      color: Colors.grey.shade800,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Ticket Details Card
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Informasi Tiket & Peserta',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Divider(height: 24),
                    _buildDetailRow('Kode Tiket', ticketCode, isCode: true),
                    const SizedBox(height: 12),
                    _buildDetailRow('Nama Peserta', attendeeName),
                    const SizedBox(height: 12),
                    _buildDetailRow('Email Kontak', attendeeEmail),
                    const SizedBox(height: 12),
                    _buildDetailRow('Kategori Tiket', ticketType),
                    const SizedBox(height: 12),
                    _buildDetailRow('Nama Event', eventTitle),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      'Waktu Scan',
                      '${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')} WIB',
                    ),
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      'Mode Sinkronisasi',
                      isOffline ? 'Tersimpan Offline' : 'Online Real-time',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Action Buttons
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text(
                'Pindai Tiket Berikutnya',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeButton,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => Navigator.pop(context),
            ),

            const SizedBox(height: 12),

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.history),
              label: const Text('Buka Riwayat Check-in'),
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CheckInHistoryScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _resolveEventTitle(
    Map<String, dynamic> result,
    Map<String, dynamic> ticketData,
  ) {
    final nestedEvent = ticketData['events'];
    final candidates = [
      ticketData['event_title'],
      ticketData['events_title'],
      ticketData['event_name'],
      if (nestedEvent is Map) nestedEvent['title'],
      result['event_title'],
    ];
    for (final candidate in candidates) {
      if (candidate is String && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return 'Tidak diketahui';
  }

  Widget _buildDetailRow(String label, String value, {bool isCode = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: AppTheme.fontSizeLabel,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: AppTheme.fontSizeBody,
              fontWeight: FontWeight.w600,
              fontFamily: isCode ? 'monospace' : null,
              color: isCode ? const Color(0xFFC94426) : null,
            ),
          ),
        ),
      ],
    );
  }
}
