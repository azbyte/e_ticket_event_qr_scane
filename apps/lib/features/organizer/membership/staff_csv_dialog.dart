/// Dialog pratinjau + unduh/salin berkas CSV daftar staf.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'staff_csv_download.dart';
import 'staff_invitation_csv.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../../../core/theme/app_theme.dart';

/// Menampilkan pratinjau CSV dan aksi unduh/salin.
///
/// Pada Flutter Web tombol "Unduh berkas CSV" memicu unduhan berkas nyata.
/// Platform lain menampilkan aksi "Salin CSV" karena belum ada penulis berkas
/// tanpa plugin tambahan.
Future<void> showStaffCsvDialog(
  BuildContext context, {
  required String eventTitle,
  required String fileName,
  required String csv,
  required int rowCount,
}) {
  final lines = csv
      .replaceFirst(staffCsvBom, '')
      .split(RegExp(r'\r?\n'))
      .where((line) => line.trim().isNotEmpty)
      .toList();
  final preview = lines.take(8).join('\n');

  return showAppDialog<void>(
    context: context,
    builder: (dialogContext) {
      final messenger = ScaffoldMessenger.of(context);
      return AlertDialog(
        key: const Key('staff-csv-dialog'),
        title: const Row(
          children: <Widget>[
            Icon(Icons.description_outlined, size: 22),
            SizedBox(width: 8),
            Expanded(child: Text('Daftar Staf (CSV)')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '$rowCount staf pada event "$eventTitle" siap dibagikan. '
                'Kolom: No, Nama, Kode Akses.',
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeLabel,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F7F7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E2E2)),
                ),
                child: SelectableText(
                  lines.length > 8 ? '$preview\n…' : preview,
                  key: const Key('staff-csv-preview'),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: AppTheme.fontSizeCaption,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Nama berkas: $fileName',
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
          OutlinedButton.icon(
            key: const Key('staff-csv-copy'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              messenger.showSnackBar(
                const SnackBar(content: Text('CSV daftar staf disalin.')),
              );
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Salin CSV'),
          ),
          if (canDownloadStaffCsvFile)
            FilledButton.icon(
              key: const Key('staff-csv-download-confirm'),
              onPressed: () {
                downloadStaffCsvFile(fileName: fileName, content: csv);
                Navigator.of(dialogContext).pop();
                messenger.showSnackBar(
                  SnackBar(content: Text('Berkas $fileName diunduh.')),
                );
              },
              icon: const Icon(Icons.download, size: 18),
              label: const Text('Unduh CSV'),
            ),
        ],
      );
    },
  );
}
