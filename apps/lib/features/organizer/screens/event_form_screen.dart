import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_utils.dart' as core;
import '../../../core/widgets/responsive_layout.dart';
import '../../../models/event/attendee_field_definition.dart';
import '../../../models/event/event_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/organizer_events/organizer_event_contract.dart';
import '../../../services/organizer_events/organizer_event_exceptions.dart';
import '../../../services/organizer_events/organizer_event_fixtures.dart';
import '../../../services/organizer_events/organizer_event_repository.dart';
import '../../../services/organizer_events/organizer_event_validators.dart';
import '../../../services/organizer_events/organizer_event_repository_factory.dart';
import '../../organizer/events/widgets/attendee_field_builder.dart';
import '../../organizer/events/screens/organizer_event_preview_screen.dart';
import '../../organizer/events/widgets/organizer_feedback_view.dart';
import '../shell/organizer_content_frame.dart';

/// Form Buat/Edit Event milik Owner (PRD 5.4 A–E).
///
/// Penyimpanan memakai backend kecuali mode demo diaktifkan secara eksplisit.
class EventFormScreen extends StatefulWidget {
  const EventFormScreen({
    super.key,
    this.eventId,
    this.repository,
    this.ownerId,
  });

  /// Null berarti membuat event baru.
  final String? eventId;

  /// Repository bersama; bila null dipakai mock baru (tetap lokal).
  final OrganizerEventRepository? repository;

  final String? ownerId;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  static const double _fieldSpacing = 12;

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _posterUrl = TextEditingController();
  late final TextEditingController _organizerName;
  late final TextEditingController _contactInfo;
  final _location = TextEditingController();
  final _onlineUrl = TextEditingController();
  final _publicInfo = TextEditingController();
  final _startDateTimeController = TextEditingController(text: 'Belum diatur');
  final _endDateTimeController = TextEditingController(text: 'Belum diatur');

  late final OrganizerEventRepository _repository;
  late final String _ownerId;

  DateTime? _startDateTime;
  DateTime? _endDateTime;
  String _timeZone = OrganizerTimeZones.all.first;
  String _format = OrganizerEventFormat.offline;
  String _category = OrganizerEventCategories.all.first;
  final Set<String> _attendeeFields = <String>{OrganizerAttendeeFields.name};
  List<AttendeeFieldDefinition> _attendeeFieldDefinitions =
      OrganizerEventDraft.defaultAttendeeFieldDefinitions;

  EventModel? _existing;
  bool _loading = false;
  bool _saving = false;
  String? _loadError;
  Map<String, String> _fieldErrors = const <String, String>{};

  bool get _isEditing => widget.eventId != null;

  @override
  void initState() {
    super.initState();
    final user = AppConfig.mockMode ? null : context.read<AuthProvider>().user;
    _organizerName = TextEditingController(
      text: AppConfig.mockMode
          ? OrganizerEventFixtures.demoOwnerName
          : user?.name ?? '',
    );
    _contactInfo = TextEditingController(
      text: AppConfig.mockMode
          ? OrganizerEventFixtures.demoOwnerEmail
          : user?.email ?? '',
    );
    _repository = widget.repository ?? createOrganizerEventRepository();
    _ownerId =
        widget.ownerId ??
        (AppConfig.mockMode
            ? OrganizerEventFixtures.demoOwnerId
            : user?.id ?? '');
    if (_isEditing) _loadExisting();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _posterUrl.dispose();
    _organizerName.dispose();
    _contactInfo.dispose();
    _location.dispose();
    _onlineUrl.dispose();
    _publicInfo.dispose();
    _startDateTimeController.dispose();
    _endDateTimeController.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final event = await _repository.getEvent(
        ownerId: _ownerId,
        eventId: widget.eventId!,
      );
      if (!mounted) return;
      setState(() {
        _existing = event;
        _title.text = event.title;
        _description.text = event.description ?? '';
        _posterUrl.text = event.posterUrl ?? '';
        _organizerName.text = event.organizerName ?? '';
        _contactInfo.text = event.contactInfo ?? '';
        _location.text = event.location ?? '';
        _onlineUrl.text = event.onlineUrl ?? '';
        _publicInfo.text = event.publicInfo ?? '';
        _startDateTime = event.startDateTime;
        _endDateTime = event.endDateTime;
        _startDateTimeController.text = core.DateUtils.formatDateTime(
          event.startDateTime,
        );
        _endDateTimeController.text = core.DateUtils.formatDateTime(
          event.endDateTime,
        );
        _timeZone = event.timeZone ?? OrganizerTimeZones.all.first;
        _format = event.eventType;
        _category = event.category ?? OrganizerEventCategories.all.first;
        _attendeeFields
          ..clear()
          ..addAll(
            event.attendeeFields.isEmpty
                ? <String>[OrganizerAttendeeFields.name]
                : event.attendeeFields,
          );
        _attendeeFieldDefinitions = OrganizerEventDraft.fromEvent(event)
            .resolvedAttendeeFieldDefinitions;
      });
    } on OrganizerEventAccessDeniedException catch (error) {
      if (mounted) setState(() => _loadError = error.message);
    } on OrganizerEventException catch (error) {
      if (mounted) setState(() => _loadError = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final now = DateTime.now();
    final base = initial ?? now.add(const Duration(days: 7));
    final date = await showDatePicker(
      context: context,
      initialDate: base.isBefore(now) ? now : base,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (!mounted) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? base.hour,
      time?.minute ?? base.minute,
    );
  }

  OrganizerEventDraft _buildDraft() {
    return OrganizerEventDraft(
      title: _title.text,
      category: _category,
      description: _description.text,
      organizerName: _organizerName.text,
      contactInfo: _contactInfo.text,
      startDateTime: _startDateTime ?? DateTime.now(),
      endDateTime: _endDateTime ?? DateTime.now(),
      timeZone: _timeZone,
      format: _format,
      posterUrl: _posterUrl.text,
      location: _location.text,
      onlineUrl: _onlineUrl.text,
      publicInfo: _publicInfo.text,
      attendeeFields: _attendeeFields.toList(growable: false),
      attendeeFieldDefinitions: _attendeeFieldDefinitions,
    );
  }

  /// Menyimpan perubahan event sebagai draft.
  Future<void> _save() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    final draftErrors = OrganizerEventValidators.validateEventDraft(
      _buildDraft(),
    );
    if (!formValid || draftErrors.isNotEmpty) {
      setState(() => _fieldErrors = draftErrors);
      if (_startDateTime == null || _endDateTime == null) {
        _showMessage('Lengkapi tanggal mulai dan tanggal selesai event.');
      } else {
        _showMessage(
          draftErrors.values.isEmpty
              ? 'Periksa kembali isian form.'
              : draftErrors.values.first,
        );
      }
      return;
    }
    setState(() {
      _fieldErrors = const <String, String>{};
      _saving = true;
    });

    try {
      final draft = _buildDraft();
      EventModel saved;
      if (_isEditing) {
        saved = await _repository.updateEvent(
          ownerId: _ownerId,
          eventId: widget.eventId!,
          draft: draft,
        );
      } else {
        saved = await _repository.createEvent(ownerId: _ownerId, draft: draft);
      }

      if (!mounted) return;
      _showMessage('Draft "${saved.title}" tersimpan.');
      Navigator.of(context).pop(true);
    } on OrganizerEventValidationException catch (error) {
      if (!mounted) return;
      setState(() => _fieldErrors = error.fieldErrors);
      _showMessage(error.firstMessage);
    } on OrganizerEventException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _preview() async {
    final draftErrors = OrganizerEventValidators.validateEventDraft(
      _buildDraft(),
    );
    if (draftErrors.isNotEmpty) {
      setState(() => _fieldErrors = draftErrors);
      _showMessage(
        'Lengkapi data sebelum pratinjau: '
        '${draftErrors.values.first}',
      );
      return;
    }
    final existing = _existing;
    final previewEvent = existing != null
        ? existing.copyWith(
            title: _title.text.trim(),
            description: _description.text.trim(),
            category: _category,
            startDateTime: _startDateTime!,
            endDateTime: _endDateTime!,
            timeZone: _timeZone,
            eventType: _format,
            location: _location.text.trim(),
            onlineUrl: _onlineUrl.text.trim(),
            contactInfo: _contactInfo.text.trim(),
            organizerName: _organizerName.text.trim(),
            publicInfo: _publicInfo.text.trim(),
            attendeeFields: _attendeeFields.toList(growable: false),
          )
        : EventModel(
            id: 'preview',
            organizerId: _ownerId,
            title: _title.text.trim(),
            description: _description.text.trim(),
            category: _category,
            startDateTime: _startDateTime!,
            endDateTime: _endDateTime!,
            timeZone: _timeZone,
            location: _location.text.trim(),
            onlineUrl: _onlineUrl.text.trim(),
            eventType: _format,
            contactInfo: _contactInfo.text.trim(),
            organizerName: _organizerName.text.trim(),
            publicInfo: _publicInfo.text.trim(),
            attendeeFields: _attendeeFields.toList(growable: false),
            status: OrganizerEventStatus.draft,
          );

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => OrganizerEventPreviewScreen(event: previewEvent),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(_isEditing ? 'Ubah Event' : 'Buat Event')),
        body: const OrganizerLoadingView(message: 'Memuat data event...'),
      );
    }
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: Text(_isEditing ? 'Ubah Event' : 'Buat Event')),
        body: OrganizerErrorView(
          message: _loadError!,
          onRetry: _isEditing ? _loadExisting : null,
        ),
      );
    }

    final theme = Theme.of(context);
    final formTheme = theme.copyWith(
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        labelStyle: theme.inputDecorationTheme.labelStyle?.copyWith(
          fontSize: AppTheme.fontSizeBody,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Ubah Event' : 'Buat Event'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Pratinjau halaman publik',
            onPressed: _saving ? null : _preview,
            icon: const Icon(Icons.visibility_outlined),
          ),
        ],
      ),
      body: OrganizerContentFrame(
        maxWidth: ResponsiveLayout.maxContentWidth,
        child: Theme(
          data: formTheme,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: <Widget>[
                if (_existing != null)
                  OrganizerInfoBanner(
                    message: AppConfig.mockMode
                        ? 'Status event saat ini: ${_existing!.statusLabel}. '
                              'Status moderasi hanya berubah melalui aksi pengajuan '
                              'atau keputusan moderator (simulasi).'
                        : 'Status event saat ini: ${_existing!.statusLabel}. '
                              'Event tayang setelah lolos validasi server; '
                              'perubahan penting dapat mengembalikan status ke '
                              'draft.',
                  ),
                if (_existing != null) const SizedBox(height: 16),
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    '* Wajib diisi',
                    style: TextStyle(
                      color: AppTheme.slateGray,
                      fontSize: AppTheme.fontSizeCaption,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
                _sectionTitle('A. Informasi dasar'),
                _responsivePair(
                  TextFormField(
                    key: const Key('event-title-field'),
                    controller: _title,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: _requiredLabel('Nama event'),
                      errorText:
                          _fieldErrors[OrganizerEventValidators.fieldTitle],
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nama event wajib diisi.'
                        : null,
                  ),
                  _dropdownField(
                    key: const Key('event-category-field'),
                    label: _requiredLabel('Kategori event'),
                    value: _category,
                    errorText:
                        _fieldErrors[OrganizerEventValidators.fieldCategory],
                    items: <DropdownMenuItem<String>>[
                      for (final category in OrganizerEventCategories.all)
                        DropdownMenuItem<String>(
                          value: category,
                          child: Text(category),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _category = value ?? _category),
                  ),
                ),
                const SizedBox(height: _fieldSpacing),
                TextFormField(
                  controller: _description,
                  maxLines: 3,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: _fieldSpacing),
                TextFormField(
                  controller: _posterUrl,
                  decoration: const InputDecoration(
                    labelText: 'URL poster (opsional)',
                    helperText:
                        'Gambar tidak diunduh; hanya disimpan sebagai teks.',
                  ),
                ),
                const SizedBox(height: _fieldSpacing),
                _responsivePair(
                  TextFormField(
                    key: const Key('event-organizer-field'),
                    controller: _organizerName,
                    decoration: InputDecoration(
                      labelText: _requiredLabel(
                        'Nama penyelenggara yang ditampilkan',
                      ),
                      errorText:
                          _fieldErrors[OrganizerEventValidators
                              .fieldOrganizerName],
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Nama penyelenggara wajib diisi.'
                        : null,
                  ),
                  TextFormField(
                    key: const Key('event-contact-field'),
                    controller: _contactInfo,
                    decoration: InputDecoration(
                      labelText: _requiredLabel(
                        'Kontak penyelenggara (email/telepon)',
                      ),
                      errorText:
                          _fieldErrors[OrganizerEventValidators
                              .fieldContactInfo],
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Kontak penyelenggara wajib diisi.'
                        : null,
                  ),
                ),
                const SizedBox(height: 24),
                _sectionTitle('B. Jadwal'),
                _responsivePair(
                  _dateTile(
                    key: const Key('event-start-tile'),
                    label: 'Mulai',
                    controller: _startDateTimeController,
                    onPick: () async {
                      final picked = await _pickDateTime(_startDateTime);
                      if (picked != null) {
                        setState(() {
                          _startDateTime = picked;
                          _startDateTimeController.text =
                              core.DateUtils.formatDateTime(picked);
                        });
                      }
                    },
                  ),
                  _dateTile(
                    key: const Key('event-end-tile'),
                    label: 'Selesai',
                    controller: _endDateTimeController,
                    onPick: () async {
                      final picked = await _pickDateTime(_endDateTime);
                      if (picked != null) {
                        setState(() {
                          _endDateTime = picked;
                          _endDateTimeController.text =
                              core.DateUtils.formatDateTime(picked);
                        });
                      }
                    },
                  ),
                ),
                if (_fieldErrors[OrganizerEventValidators.fieldEnd] != null)
                  _errorText(_fieldErrors[OrganizerEventValidators.fieldEnd]!),
                const SizedBox(height: _fieldSpacing),
                _dropdownField(
                  key: const Key('event-timezone-field'),
                  label: 'Zona waktu',
                  value: _timeZone,
                  items: <DropdownMenuItem<String>>[
                    for (final zone in OrganizerTimeZones.all)
                      DropdownMenuItem<String>(
                        value: zone,
                        child: Text(OrganizerTimeZones.label(zone)),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _timeZone = value ?? _timeZone),
                ),
                const SizedBox(height: 24),
                _sectionTitle('C. Lokasi dan format'),
                _dropdownField(
                  key: const Key('event-format-field'),
                  label: _requiredLabel('Format event'),
                  value: _format,
                  errorText: _fieldErrors[OrganizerEventValidators.fieldFormat],
                  items: <DropdownMenuItem<String>>[
                    for (final format in OrganizerEventFormat.all)
                      DropdownMenuItem<String>(
                        value: format,
                        child: Text(OrganizerEventFormat.label(format)),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _format = value ?? _format),
                ),
                const SizedBox(height: _fieldSpacing),
                if (_format == OrganizerEventFormat.hybrid)
                  _responsivePair(_locationField(), _onlineUrlField())
                else if (_format == OrganizerEventFormat.offline)
                  _locationField()
                else if (_format == OrganizerEventFormat.online)
                  _onlineUrlField()
                else
                  _responsivePair(_locationField(), _onlineUrlField()),
                const SizedBox(height: 24),
                _sectionTitle('D. Kategori tiket'),
                const Text(
                  'Kategori tiket dikelola pada detail event setelah draft tersimpan '
                  'agar aturan kuota dan riwayat transaksi dapat dijaga.',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeLabel,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 24),
                _sectionTitle('E. Pengaturan registrasi'),
                AttendeeFieldBuilder(
                  fields: _attendeeFieldDefinitions,
                  errorText:
                      _fieldErrors[OrganizerEventValidators
                          .fieldAttendeeFields],
                  onChanged: (fields) => setState(() {
                    _attendeeFieldDefinitions = fields;
                    _attendeeFields
                      ..clear()
                      ..addAll(fields.map((field) => field.key));
                  }),
                ),
                const SizedBox(height: _fieldSpacing),
                TextFormField(
                  controller: _publicInfo,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Informasi yang tampil di halaman publik',
                  ),
                ),
                const SizedBox(height: 12),
                const OrganizerInfoBanner(
                  message:
                      'Batas waktu pembayaran mengikuti kebijakan platform '
                      'yang belum ditetapkan, sehingga tidak dapat diatur di sini.',
                  icon: Icons.schedule,
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _buildActions(),
    );
  }

  Widget _dropdownField({
    required Key key,
    required String label,
    required String value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    String? errorText,
  }) => DropdownButtonFormField<String>(
    key: key,
    initialValue: value,
    isExpanded: true,
    style: Theme.of(context).textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w400),
    decoration: InputDecoration(labelText: label, errorText: errorText),
    items: items,
    onChanged: onChanged,
  );

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: AppTheme.fontSizeCardHeading,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
    ),
  );

  String _requiredLabel(String label) => '$label *';

  Widget _responsivePair(Widget first, Widget second) {
    if (ResponsiveLayout.isCompact(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          first,
          const SizedBox(height: _fieldSpacing),
          second,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: first),
        const SizedBox(width: 16),
        Expanded(child: second),
      ],
    );
  }

  Widget _locationField() => TextFormField(
    key: const Key('event-location-field'),
    controller: _location,
    decoration: InputDecoration(
      labelText: _requiredLabel('Alamat lokasi'),
      errorText: _fieldErrors[OrganizerEventValidators.fieldLocation],
    ),
    validator: (value) => value == null || value.trim().isEmpty
        ? 'Alamat lokasi wajib diisi untuk event offline/hybrid.'
        : null,
  );

  Widget _onlineUrlField() => TextFormField(
    key: const Key('event-online-field'),
    controller: _onlineUrl,
    decoration: InputDecoration(
      labelText: _requiredLabel('Tautan online'),
      hintText: 'https://',
      errorText: _fieldErrors[OrganizerEventValidators.fieldOnlineUrl],
    ),
    validator: (value) {
      final text = value?.trim() ?? '';
      if (text.isEmpty) {
        return 'Tautan online wajib untuk event online/hybrid.';
      }
      if (!text.startsWith('http://') && !text.startsWith('https://')) {
        return 'Tautan harus diawali http:// atau https://.';
      }
      return null;
    },
  );

  Widget _errorText(String message) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      message,
      style: const TextStyle(
        color: AppTheme.errorColor,
        fontSize: AppTheme.fontSizeCaption,
      ),
    ),
  );

  Widget _dateTile({
    required Key key,
    required String label,
    required TextEditingController controller,
    required Future<void> Function() onPick,
  }) => TextFormField(
    key: key,
    controller: controller,
    readOnly: true,
    showCursor: false,
    onTap: onPick,
    decoration: InputDecoration(
      labelText: _requiredLabel(label),
      suffixIcon: const Icon(Icons.calendar_month_outlined),
    ),
  );

  Widget _buildActions() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = constraints.maxWidth;
            final buttonWidth = ResponsiveLayout.isCompact(context)
                ? availableWidth
                : availableWidth < 420
                ? availableWidth
                : 420.0;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: buttonWidth,
                  child: OutlinedButton(
                    key: const Key('event-save-draft-button'),
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan draft'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
