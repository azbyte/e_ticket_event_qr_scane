/// Dialog "Tambah Staf" yang hanya meminta nama staf.
///
/// Sesuai alur lapangan, Organizer tidak mengatur izin staf: staf hanya
/// melakukan registrasi/scan dengan kode akses. Backend menetapkan izin bawaan
/// (`VIEW_EVENT`, `SCAN_TICKET`, `CHECK_IN_TICKET`) saat undangan dibuat.
library;

import 'package:flutter/material.dart';

import '../../../core/errors/app_exception.dart';
import '../../../services/organizer_membership/staff_invitation_service.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../../../core/theme/app_theme.dart';

/// Menampilkan dialog penambahan staf.
///
/// Mengembalikan [StaffInvitation] yang baru dibuat (beserta kode akses) atau
/// `null` bila Organizer membatalkan.
Future<StaffInvitation?> showAddStaffDialog(
  BuildContext context, {
  required String eventId,
  required String eventTitle,
  StaffInvitationService? service,
}) {
  return showAppDialog<StaffInvitation>(
    context: context,
    builder: (dialogContext) => _AddStaffDialog(
      eventId: eventId,
      eventTitle: eventTitle,
      service: service ?? StaffInvitationService(),
    ),
  );
}

/// Pesan kegagalan yang layak dibaca Organizer (tanpa prefix kelas exception).
String describeStaffInvitationError(Object error) {
  if (error is AppException) {
    final message = error.message.trim();
    return message.isEmpty
        ? 'Staf gagal ditambahkan. Silakan coba lagi.'
        : message;
  }
  final text = error.toString();
  return text.startsWith('Exception: ')
      ? text.substring('Exception: '.length)
      : text;
}

class _AddStaffDialog extends StatefulWidget {
  const _AddStaffDialog({
    required this.eventId,
    required this.eventTitle,
    required this.service,
  });

  final String eventId;
  final String eventTitle;
  final StaffInvitationService service;

  @override
  State<_AddStaffDialog> createState() => _AddStaffDialogState();
}

class _AddStaffDialogState extends State<_AddStaffDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  bool _isSubmitting = false;
  String? _submitError;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    try {
      final invitation = await widget.service.create(
        eventId: widget.eventId,
        name: _nameController.text.trim(),
        // Hanya dipakai mode demo agar halaman akses staf menampilkan judul
        // event yang benar; mode API mengambilnya dari server.
        eventTitle: widget.eventTitle,
      );
      if (!mounted) return;
      Navigator.of(context).pop(invitation);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError = describeStaffInvitationError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('staff-add-dialog'),
      title: const Row(
        children: <Widget>[
          Icon(Icons.person_add_alt_1, size: 22),
          SizedBox(width: 8),
          Expanded(child: Text('Tambah Staf')),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Masukkan nama staf untuk event "${widget.eventTitle}". '
                'Sistem membuat kode akses unik yang dapat Anda bagikan; staf '
                'tidak perlu memiliki akun.',
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeLabel,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('staff-add-name-field'),
                controller: _nameController,
                autofocus: true,
                enabled: !_isSubmitting,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Nama staf',
                  hintText: 'Contoh: Ahmad Dhani',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                validator: (value) {
                  final name = (value ?? '').trim();
                  if (name.isEmpty) return 'Nama staf wajib diisi.';
                  if (name.length < 2) {
                    return 'Nama staf minimal 2 karakter.';
                  }
                  if (name.length > 80) {
                    return 'Nama staf maksimal 80 karakter.';
                  }
                  return null;
                },
              ),
              if (_submitError != null) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  key: const Key('staff-add-error'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    _submitError!,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: Colors.red.shade900,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('staff-add-submit'),
          onPressed: _isSubmitting ? null : _submit,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Tambah Staf'),
        ),
      ],
    );
  }
}
