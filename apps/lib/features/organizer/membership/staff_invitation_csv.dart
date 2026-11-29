/// Pembuat berkas CSV daftar staf panitia (No, Nama, Kode Akses).
///
/// Dipakai halaman detail event agar Organizer dapat membagikan satu berkas
/// berisi nama staf dan kode aksesnya. Format sengaja hanya tiga kolom sesuai
/// kebutuhan lapangan: nomor urut, nama staf, dan kode akses.
library;

import '../../../services/organizer_membership/staff_invitation_service.dart';

/// Judul kolom CSV.
const List<String> staffCsvHeader = <String>['No', 'Nama', 'Kode Akses'];

/// Byte-order mark agar Excel membaca berkas sebagai UTF-8.
const String staffCsvBom = '\uFEFF';

/// Staf yang kodenya masih dapat dipakai: memiliki kode akses, belum dicabut,
/// dan belum kedaluwarsa. Staf yang dicabut/kedaluwarsa tidak diekspor karena
/// kodenya sudah tidak berlaku dan menyesatkan penerima.
///
/// [now] dapat diinjeksi untuk pengujian. Selain status `EXPIRED` dari server,
/// tanggal berlaku yang sudah lewat juga dianggap kedaluwarsa agar berkas tidak
/// memuat kode mati bila status belum diperbarui.
List<StaffInvitation> distributableStaff(
  Iterable<StaffInvitation> invitations, {
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  return invitations
      .where((invitation) {
        if (invitation.isRevoked || invitation.isExpired) return false;
        final expiresAt = invitation.expiresAt;
        if (expiresAt != null && !expiresAt.isAfter(reference)) return false;
        return invitation.accessCode?.trim().isNotEmpty ?? false;
      })
      .toList(growable: false);
}

/// Membangun isi CSV (`No,Nama,Kode Akses`) dari daftar staf.
///
/// - Nomor urut dimulai dari 1 sesuai urutan daftar.
/// - Nilai yang mengandung koma, tanda kutip, atau baris baru dikutip ganda.
/// - Nilai yang diawali `=`, `+`, `-`, `@`, tab, atau CR diberi awalan `'`
///   untuk mencegah formula injection saat dibuka di spreadsheet.
/// - Baris diakhiri CRLF dan berkas diawali BOM agar terbaca rapi di Excel.
String buildStaffCsv(Iterable<StaffInvitation> invitations) {
  final buffer = StringBuffer(staffCsvBom)
    ..write(staffCsvHeader.map(_csvField).join(','))
    ..write('\r\n');
  var number = 0;
  for (final invitation in invitations) {
    number += 1;
    buffer
      ..write(number)
      ..write(',')
      ..write(_csvField(invitation.staffName))
      ..write(',')
      ..write(_csvField(invitation.accessCode ?? ''))
      ..write('\r\n');
  }
  return buffer.toString();
}

/// Nama berkas CSV yang aman, mis. `staf-tech-innovation-summit.csv`.
String staffCsvFileName(String eventTitle) {
  final slug = eventTitle
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp('^-+|-+\$'), '');
  return 'staf-${slug.isEmpty ? 'event' : slug}.csv';
}

String _csvField(String value) {
  final sanitized = _sanitizeFormula(value);
  final needsQuotes =
      sanitized.contains(',') ||
      sanitized.contains('"') ||
      sanitized.contains('\n') ||
      sanitized.contains('\r');
  final escaped = sanitized.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}

String _sanitizeFormula(String value) {
  if (value.isEmpty) return value;
  const dangerousPrefixes = <String>['=', '+', '-', '@', '\t', '\r'];
  final risky = dangerousPrefixes.any(value.startsWith);
  return risky ? "'$value" : value;
}
