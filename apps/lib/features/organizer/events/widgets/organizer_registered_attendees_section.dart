/// Bagian "Daftar Peserta" pada tab Ringkasan detail event.
///
/// Menampilkan maksimal tiga peserta, pencarian nama/email atas
/// **seluruh** peserta event, serta unduhan CSV seluruh peserta.
///
/// Data berasal dari backend (`/events/:id/registrations` dan
/// `/registrations/export`) yang membaca seluruh peserta tersimpan dan status
/// pembayarannya. Tidak ada data contoh di klien.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/csv_download.dart';
import '../../../../core/utils/date_utils.dart' as core;
import '../../../../core/widgets/skeleton/skeleton.dart';
import '../../../../models/event/attendee_field_definition.dart';
import '../../../../services/organizer_operations/event_registration_service.dart';

class OrganizerRegisteredAttendeesSection extends StatefulWidget {
  const OrganizerRegisteredAttendeesSection({
    super.key,
    required this.eventId,
    this.service,
  });

  final String eventId;

  /// Dapat diinjeksi untuk pengujian; default memakai service produksi.
  final EventRegistrationService? service;

  @override
  State<OrganizerRegisteredAttendeesSection> createState() =>
      _OrganizerRegisteredAttendeesSectionState();
}

class _OrganizerRegisteredAttendeesSectionState
    extends State<OrganizerRegisteredAttendeesSection> {
  /// Jumlah peserta yang ditampilkan tanpa pencarian.
  static const int _previewCount = 3;

  /// Batas hasil pencarian agar daftar tetap ringkas namun mencakup data nyata.
  static const int _searchLimit = 50;

  late final EventRegistrationService _service =
      widget.service ?? EventRegistrationService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  EventRegistrationPage? _page;
  bool _isLoading = true;
  bool _isDownloading = false;
  String? _error;
  String _activeSearch = '';

  /// Mode demo tidak memakai akun/event nyata, sehingga data peserta tidak
  /// dapat diambil dari database. Tidak ada data contoh yang ditampilkan:
  /// bagian ini menjelaskan kondisinya dan menonaktifkan unduhan.
  bool get _isDemoMode => widget.service == null && AppConfig.mockMode;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(OrganizerRegisteredAttendeesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventId != widget.eventId) _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({String? search}) async {
    final term = (search ?? _activeSearch).trim();
    _debounce?.cancel();
    if (_isDemoMode) {
      // Tidak ada permintaan ke server pada mode demo: event demo tidak ada di
      // database sehingga hasilnya tidak akan mencerminkan data nyata.
      setState(() {
        _isLoading = false;
        _error = null;
        _activeSearch = term;
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
      _activeSearch = term;
    });
    try {
      final page = await _service.list(
        widget.eventId,
        search: term,
        limit: term.isEmpty ? _previewCount : _searchLimit,
      );
      if (!mounted) return;
      setState(() => _page = page);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _error = _describeError(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    // Perbarui ikon hapus pencarian tanpa menunggu permintaan ke server.
    setState(() {});
    // Tunggu pengguna berhenti mengetik agar tidak membanjiri server.
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _load(search: value);
    });
  }

  Future<void> _downloadCsv() async {
    if (_isDownloading) return;
    setState(() {
      _isDownloading = true;
      _error = null;
    });
    try {
      final csv = await _service.exportCsv(widget.eventId);
      if (!mounted) return;
      if (canDownloadCsvFile) {
        downloadCsvFile(fileName: csv.fileName, content: csv.content);
        _notify(
          'Berkas ${csv.fileName} diunduh'
          '${csv.rowCount > 0 ? ' (${csv.rowCount} peserta)' : ''}.',
          success: true,
        );
      } else {
        // Platform tanpa penulis berkas: berikan isi CSV agar tetap terpakai.
        await Clipboard.setData(ClipboardData(text: csv.content));
        _notify(
          'CSV ${csv.fileName} disalin ke clipboard '
          '(${csv.rowCount} peserta).',
          success: true,
        );
      }
    } on Exception catch (error) {
      if (!mounted) return;
      _notify(_describeError(error), success: false);
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  void _notify(String message, {required bool success}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: success ? null : AppTheme.softRedBg,
          duration: Duration(seconds: success ? 4 : 6),
        ),
      );
  }

  static String _describeError(Object error) {
    final text = error.toString();
    return text.startsWith('Exception: ')
        ? text.substring('Exception: '.length)
        : text;
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final total = page?.totalCount ?? 0;

    return Card(
      key: const Key('event-registered-attendees-section'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildHeader(total),
            const SizedBox(height: 4),
            Text(
              'Peserta dan status pembayaran yang tercatat untuk event ini.',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.slateGray,
              ),
            ),
            if (_isDemoMode) ...<Widget>[
              const SizedBox(height: 12),
              _buildDemoNotice(),
            ] else ...<Widget>[
              const SizedBox(height: 12),
              _buildSearchField(),
              const SizedBox(height: 12),
              _buildDownloadButton(hasData: total > 0),
              ..._buildContent(),
            ],
          ],
        ),
      ),
    );
  }

  /// Keterangan mode demo: data peserta hanya tersedia dari backend.
  Widget _buildDemoNotice() => Container(
    key: const Key('event-registered-attendees-demo'),
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppTheme.softAmberBg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppTheme.warningColor.withValues(alpha: 0.35)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.info_outline, size: 18, color: AppTheme.warningColor),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Mode demo aktif. Data peserta diambil langsung dari database, '
            'sehingga hanya tampil setelah aplikasi terhubung ke backend dan '
            'masuk dengan akun Organizer pemilik event.',
            style: TextStyle(fontSize: AppTheme.fontSizeCaption, height: 1.45),
          ),
        ),
      ],
    ),
  );

  Widget _buildHeader(int total) {
    final searching = _activeSearch.isNotEmpty;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            'Daftar Peserta',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (_isLoading)
          const AppShimmer(
            child: SkeletonPill(
              key: Key('event-registered-attendees-loading'),
              width: 64,
              height: 18,
            ),
          )
        else if (total > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppTheme.softGreenBg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              searching ? '$total cocok' : '$total peserta',
              key: const Key('event-registered-attendees-count'),
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                fontWeight: FontWeight.w600,
                color: AppTheme.successColor,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSearchField() => TextField(
    key: const Key('event-registered-attendees-search'),
    controller: _searchController,
    onChanged: _onSearchChanged,
    textInputAction: TextInputAction.search,
    onSubmitted: (value) => _load(search: value),
    decoration: InputDecoration(
      isDense: true,
      hintText: 'Cari nama atau email peserta',
      prefixIcon: const Icon(Icons.search, size: 20),
      suffixIcon: _searchController.text.isEmpty
          ? null
          : IconButton(
              key: const Key('event-registered-attendees-search-clear'),
              tooltip: 'Hapus pencarian',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () {
                _searchController.clear();
                _load(search: '');
              },
            ),
    ),
  );

  Widget _buildDownloadButton({required bool hasData}) {
    // Nonaktif saat memuat, sedang mengunduh, atau belum ada peserta berhasil.
    final enabled = hasData && !_isDownloading && !_isLoading;
    return Align(
      alignment: Alignment.centerLeft,
      child: FilledButton.tonalIcon(
        key: const Key('event-registered-attendees-download'),
        onPressed: enabled ? _downloadCsv : null,
        icon: _isDownloading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.download_outlined, size: 18),
        label: Text(
          _isDownloading ? 'Menyiapkan CSV...' : 'Unduh Data Peserta',
        ),
      ),
    );
  }

  List<Widget> _buildContent() {
    // Pemuatan awal: tampilkan kerangka baris peserta, bukan area kosong.
    if (_isLoading && _page == null) {
      return <Widget>[
        const SizedBox(height: 14),
        const SkeletonBlock(
          announce: false,
          child: Column(
            children: <Widget>[
              SkeletonListCard(
                margin: EdgeInsets.only(bottom: 8),
                showTrailing: false,
              ),
              SkeletonListCard(
                margin: EdgeInsets.only(bottom: 8),
                showTrailing: false,
              ),
              SkeletonListCard(margin: EdgeInsets.zero, showTrailing: false),
            ],
          ),
        ),
      ];
    }
    if (_page == null) {
      return _error == null
          ? const <Widget>[]
          : <Widget>[const SizedBox(height: 12), _buildErrorBox(_error!)];
    }
    if (_error != null) {
      return <Widget>[const SizedBox(height: 12), _buildErrorBox(_error!)];
    }
    final page = _page!;
    if (page.registrations.isEmpty) {
      return <Widget>[const SizedBox(height: 12), _buildEmptyState()];
    }
    return <Widget>[
      const SizedBox(height: 14),
      if (_activeSearch.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Terbaru',
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3,
              color: AppTheme.slateGray,
            ),
          ),
        ),
      for (var index = 0; index < page.registrations.length; index++)
        Padding(
          padding: EdgeInsets.only(
            bottom: index == page.registrations.length - 1 ? 0 : 8,
          ),
          child: _RegistrationRow(
            registration: page.registrations[index],
            fieldDefinitions: page.attendeeFields,
            index: index + 1,
          ),
        ),
      if (_activeSearch.isNotEmpty &&
          page.totalCount > page.registrations.length)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Menampilkan ${page.registrations.length} dari '
            '${page.totalCount} peserta yang cocok. Unduh CSV untuk data '
            'lengkap.',
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.slateGray,
            ),
          ),
        ),
    ];
  }

  Widget _buildEmptyState() {
    final searching = _activeSearch.isNotEmpty;
    return Container(
      key: const Key('event-registered-attendees-empty'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.warmLightGray,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            searching ? Icons.search_off : Icons.groups_outlined,
            size: 20,
            color: AppTheme.slateGray,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              searching
                  ? 'Tidak ada peserta yang cocok dengan "$_activeSearch".'
                  : 'Belum ada peserta yang tercatat.',
              style: const TextStyle(fontSize: AppTheme.fontSizeCaption),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBox(String message) => Container(
    key: const Key('event-registered-attendees-error'),
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppTheme.softRedBg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppTheme.errorColor.withValues(alpha: 0.35)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.error_outline, size: 18, color: AppTheme.errorColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Data peserta gagal dimuat: $message',
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.errorColor,
            ),
          ),
        ),
        TextButton(
          key: const Key('event-registered-attendees-retry'),
          onPressed: _isLoading ? null : () => _load(),
          child: const Text('Coba lagi'),
        ),
      ],
    ),
  );
}

/// Satu baris peserta: nomor urut, nama, email, kategori tiket, dan waktu
/// pendaftaran.
///
/// Pada layar sempit kategori tiket dan waktu turun ke bawah nama/email agar
/// teks tidak terpotong atau berdesakan.
class _RegistrationRow extends StatelessWidget {
  const _RegistrationRow({
    required this.registration,
    required this.fieldDefinitions,
    required this.index,
  });

  final EventRegistration registration;
  final List<AttendeeFieldDefinition> fieldDefinitions;
  final int index;

  @override
  Widget build(BuildContext context) {
    final configuredKeys = <String>{};
    final dynamicAnswers = <String>[];
    for (final field in fieldDefinitions) {
      configuredKeys.add(field.key);
      if (field.key == 'name' || field.key == 'email') continue;
      final value = field.key == 'phone'
          ? registration.phone
          : registration.customFields[field.key] ??
                (field.key == 'organization'
                    ? registration.organization
                    : null);
      dynamicAnswers.add(
        '${field.label}: ${value == null || value.toString().isEmpty ? '—' : value}',
      );
    }
    for (final entry in registration.customFields.entries) {
      if (configuredKeys.contains(entry.key) ||
          entry.key == 'name' ||
          entry.key == 'email' ||
          entry.key == 'phone') {
        continue;
      }
      dynamicAnswers.add('${entry.key}: ${entry.value ?? '—'}');
    }
    if (!configuredKeys.contains('phone') &&
        registration.phone != null &&
        registration.phone!.isNotEmpty) {
      dynamicAnswers.add('Nomor telepon: ${registration.phone}');
    }
    if (!configuredKeys.contains('organization') &&
        registration.organization != null &&
        registration.organization!.isNotEmpty) {
      dynamicAnswers.add('Instansi/organisasi: ${registration.organization}');
    }

    final paymentStatus = registration.paymentStatus.toUpperCase();
    final paymentStatusLabel = switch (paymentStatus) {
      'PAID' => 'Lunas',
      'PENDING' || 'PENDING_PAYMENT' => 'Menunggu pembayaran',
      'FAILED' => 'Gagal',
      'EXPIRED' => 'Kedaluwarsa',
      'CANCELLED' => 'Dibatalkan',
      _ => paymentStatus,
    };
    final paymentStatusColor = switch (paymentStatus) {
      'PAID' => AppTheme.successColor,
      'FAILED' => AppTheme.errorColor,
      _ => AppTheme.warningColor,
    };

    final nameAndEmail = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          registration.name,
          key: Key('registered-attendee-name-$index'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeBody,
            fontWeight: FontWeight.w600,
            color: AppTheme.offBlack,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          registration.email,
          key: Key('registered-attendee-email-$index'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            color: AppTheme.slateGray,
          ),
        ),
        if (dynamicAnswers.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            dynamicAnswers.join(' · '),
            key: Key('registered-attendee-fields-$index'),
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              color: AppTheme.slateGray,
            ),
          ),
        ],
      ],
    );

    final meta = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          registration.ticketType,
          key: Key('registered-attendee-ticket-$index'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            fontWeight: FontWeight.w600,
            color: AppTheme.primaryColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          paymentStatusLabel,
          key: Key('registered-attendee-payment-status-$index'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            fontWeight: FontWeight.w600,
            color: paymentStatusColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Waktu pendaftaran: ${_formatRegisteredAt(registration.registeredAt)}',
          key: Key('registered-attendee-time-$index'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            color: AppTheme.slateGray,
          ),
        ),
        Text(
          'Waktu pembayaran: ${_formatRegisteredAt(registration.paymentStartedAt)}',
          key: Key('registered-attendee-payment-started-$index'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            color: AppTheme.slateGray,
          ),
        ),
        Text(
          'Waktu selesai: ${_formatRegisteredAt(registration.paidAt)}',
          key: Key('registered-attendee-payment-completed-$index'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            color: AppTheme.slateGray,
          ),
        ),
      ],
    );

    return Container(
      key: Key('registered-attendee-row-$index'),
      padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppTheme.softTerracottaBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.subtleGray),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.pureWhite,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.subtleGray),
            ),
            child: Text(
              '${registration.registrationSequence ?? index}',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                fontWeight: FontWeight.w500,
                color: AppTheme.slateGray,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 260) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      nameAndEmail,
                      const SizedBox(height: 6),
                      meta,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 3, child: nameAndEmail),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: meta),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Waktu pendaftaran dalam format aplikasi; `-` bila tidak tersedia.
  static String _formatRegisteredAt(DateTime? value) =>
      value == null ? '-' : core.DateUtils.formatDateTime(value);
}
