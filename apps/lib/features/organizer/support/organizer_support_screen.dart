/// Organizer help center and complaint ticket tracking screen (FR-95, FR-96).
///
/// Features FAQ guidance, trouble ticket submission, secure ticket number tracking,
/// and public resolution replies (admin internal notes strictly hidden).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../../../core/validators/input_validator.dart';
import '../../../models/report/support_report_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_support/organizer_support_service.dart';
import '../shell/organizer_shell.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/skeleton/skeleton.dart';

class OrganizerSupportScreen extends StatefulWidget {
  const OrganizerSupportScreen({
    super.key,
    this.initialTab = 0,
    this.supportService,
  });

  final int initialTab;
  final OrganizerSupportService? supportService;

  @override
  State<OrganizerSupportScreen> createState() => _OrganizerSupportScreenState();
}

class _OrganizerSupportScreenState extends State<OrganizerSupportScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final OrganizerSupportService _service =
      widget.supportService ?? OrganizerSupportService.instance;

  List<OrganizerComplaintModel> _complaints = [];
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _loadError;

  // Form controllers
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _subjectController = TextEditingController();
  final _descController = TextEditingController();
  String _selectedCategory = 'Moderasi Event';

  /// Identitas Organizer yang sedang login; dipakai sebagai `user_id` laporan
  /// agar pengaduan benar-benar terhubung ke akun nyata (bukan id demo).
  String get _organizerId {
    final user = context.read<AuthProvider>().user;
    final id = user?.id ?? '';
    if (id.isEmpty) {
      throw StateError('Sesi Organizer tidak valid. Silakan masuk kembali.');
    }
    return id;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab,
    );
    // Email kontak default diambil dari akun yang login dan tetap dapat diubah.
    _emailController.text = context.read<AuthProvider>().user?.email ?? '';
    _loadComplaints();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailController.dispose();
    _subjectController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _loadComplaints() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final list = await _service.listComplaints(_organizerId);
      if (!mounted) return;
      setState(() {
        _complaints = list;
      });
    } on Exception catch (error) {
      if (mounted) setState(() => _loadError = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitComplaint() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final created = await _service.submitComplaint(
        organizerId: _organizerId,
        email: _emailController.text.trim(),
        category: _selectedCategory,
        subject: _subjectController.text.trim(),
        description: _descController.text.trim(),
      );
      if (!mounted) return;
      _subjectController.clear();
      _descController.clear();
      setState(() {
        _complaints = [
          created,
          ..._complaints.where((item) => item.id != created.id),
        ];
        _loadError = null;
      });
      _tabController.animateTo(1); // Jump to complaints list tab
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Laporan ${created.ticketNumber} berhasil dikirim.'),
          backgroundColor: Colors.green.shade800,
        ),
      );
      try {
        final refreshed = await _service.listComplaints(_organizerId);
        if (!mounted) return;
        setState(() {
          if (refreshed.any((item) => item.id == created.id)) {
            _complaints = refreshed;
          } else {
            _complaints = [created, ...refreshed];
          }
        });
      } on Exception {
        // Pertahankan item yang baru dibuat di daftar bila refresh sesaat gagal.
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Laporan gagal dibuat: $error')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showDetailDialog(OrganizerComplaintModel complaint) {
    final statusMeta = ReportStatusMeta.of(complaint.status);
    showAppDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.assignment_outlined, color: AppTheme.primaryColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                complaint.ticketNumber,
                style: const TextStyle(fontSize: AppTheme.fontSizeBodyLarge),
              ),
            ),
            _buildStatusBadge(complaint.status),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                complaint.subject,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizeBody,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Kategori: ${complaint.category} • ${complaint.createdAt.day}/${complaint.createdAt.month}/${complaint.createdAt.year}',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.neutral,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _getStatusColor(complaint.status)
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _getStatusColor(complaint.status)
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  '${statusMeta.label}: ${statusMeta.description}',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: _getStatusColor(complaint.status),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                complaint.description,
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeLabel,
                  height: 1.4,
                ),
              ),
              const Divider(height: 20),
              const Text(
                'Komentar / Respon Admin:',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  fontSize: AppTheme.fontSizeLabel,
                ),
              ),
              const SizedBox(height: 8),
              if (complaint.replies.isEmpty)
                Text(
                  'Belum ada tanggapan dari Admin.',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.neutral,
                  ),
                )
              else
                ...complaint.replies.map((r) {
                  final isAdmin = r.isFromAdmin;
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isAdmin
                          ? AppTheme.softTerracottaBg
                          : AppTheme.warmLightGray,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.subtleGray),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              r.sender,
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: AppTheme.fontSizeCaption,
                                color: isAdmin
                                    ? AppTheme.primaryColor
                                    : AppTheme.offBlack,
                              ),
                            ),
                            Text(
                              '${r.sentAt.day}/${r.sentAt.month} ${r.sentAt.hour.toString().padLeft(2, '0')}:${r.sentAt.minute.toString().padLeft(2, '0')}',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeMicro,
                                color: AppTheme.neutral,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          r.message,
                          style: const TextStyle(
                            fontSize: AppTheme.fontSizeCaption,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 8),
              // Note per FR-96: internal notes are completely excluded from presentation
              Text(
                'Catatan: Tiket dipantau oleh Helpdesk Platform E-Ticket.',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.neutral,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OrganizerShell(
      currentRoute: AppRoutes.organizerSupport,
      title: 'Pusat Bantuan & Laporan',
      child: Column(
        children: [
          TabBar(
            controller: _tabController,
            tabs: const [
              Tab(
                icon: Icon(Icons.help_center_outlined),
                text: 'FAQ & Bantuan',
              ),
              Tab(
                icon: Icon(Icons.support_agent_outlined),
                text: 'Laporan Saya',
              ),
              Tab(icon: Icon(Icons.add_comment_outlined), text: 'Buat Laporan'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildFaqTab(),
                _buildComplaintsTab(),
                _buildCreateComplaintTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaqTab() {
    final faqs = _service.getFaqs();
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        Card(
          color: AppTheme.warmLightGray,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppTheme.subtleGray),
          ),
          child: Padding(
            padding: EdgeInsets.all(16.0),
            child: Row(
              children: [
                Icon(
                  Icons.headset_mic_outlined,
                  color: AppTheme.primaryColor,
                  size: 36,
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kontak Dukungan Resmi',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBodyLarge,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Email: support@eticketplatform.id\nWhatsApp: +62 812-3456-7890 (Hari Kerja 09:00 - 17:00)',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: AppTheme.offBlack,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Pertanyaan yang Sering Diajukan (FAQ):',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        ...faqs.map(
          (faq) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              title: Text(
                faq.question,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizeLabel,
                ),
              ),
              subtitle: Text(
                faq.category,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.neutral,
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    faq.answer,
                    style: const TextStyle(
                      fontSize: AppTheme.fontSizeLabel,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildComplaintsTab() {
    if (_isLoading) {
      return const _ComplaintsSkeleton();
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _loadComplaints,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_complaints.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadComplaints,
        child: ListView(
          children: [
            const SizedBox(height: 100),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.mark_email_read_outlined,
                    size: 64,
                    color: AppTheme.textMuted,
                  ),
                  const SizedBox(height: 12),
                  const Text('Belum ada tiket keluhan yang diajukan.'),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _loadComplaints,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Muat Ulang'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadComplaints,
      child: ListView.separated(
        padding: const EdgeInsets.all(16.0),
        itemCount: _complaints.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final c = _complaints[index];
          final statusMeta = ReportStatusMeta.of(c.status);
          final statusColor = _getStatusColor(c.status);
          final adminReplies = c.replies.where((r) => r.isFromAdmin).toList();
          final shownReplies = adminReplies.isNotEmpty
              ? adminReplies
              : c.replies;

          return Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _showDetailDialog(c),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: statusColor.withValues(alpha: 0.14),
                          child: Icon(
                            Icons.report_problem_outlined,
                            size: 18,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.ticketNumber,
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: AppTheme.fontSizeBody,
                            ),
                          ),
                        ),
                        _buildStatusBadge(c.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      c.subject,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTheme.fontSizeBody,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${c.category} • ${c.createdAt.day}/${c.createdAt.month}/${c.createdAt.year}',
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: AppTheme.slateGray,
                      ),
                    ),
                    if (c.description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        c.description,
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeLabel,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      statusMeta.description,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: statusColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Divider(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: shownReplies.isNotEmpty
                            ? AppTheme.softTerracottaBg
                            : AppTheme.surfaceColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: shownReplies.isNotEmpty
                              ? AppTheme.primaryColor.withValues(alpha: 0.25)
                              : AppTheme.subtleGray,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.forum_outlined,
                                size: 15,
                                color: shownReplies.isNotEmpty
                                    ? AppTheme.primaryColor
                                    : AppTheme.slateGray,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Respon Admin',
                                style: TextStyle(
                                  fontSize: AppTheme.fontSizeCaption,
                                  fontWeight: FontWeight.w600,
                                  color: shownReplies.isNotEmpty
                                      ? AppTheme.primaryColor
                                      : AppTheme.neutralStrong,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (shownReplies.isEmpty)
                            Text(
                              'Belum ada respon atau komentar dari Admin.',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeCaption,
                                color: AppTheme.slateGray,
                              ),
                            )
                          else
                            ...shownReplies.map(
                              (reply) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          reply.sender,
                                          style: const TextStyle(
                                            fontSize: AppTheme.fontSizeCaption,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        Text(
                                          '${reply.sentAt.day}/${reply.sentAt.month} ${reply.sentAt.hour.toString().padLeft(2, '0')}:${reply.sentAt.minute.toString().padLeft(2, '0')}',
                                          style: TextStyle(
                                            fontSize: AppTheme.fontSizeMicro,
                                            color: AppTheme.slateGray,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      reply.message,
                                      style: const TextStyle(
                                        fontSize: AppTheme.fontSizeLabel,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCreateComplaintTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Formulir Pengaduan & Bantuan Penyelenggara',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Sampaikan kendala teknis, status moderasi event, atau pertanyaan langganan kepada tim admin platform.',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.neutralStrong,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'Email Kontak Organizer *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              validator: InputValidator.email,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              decoration: const InputDecoration(
                labelText: 'Kategori Masalah *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem(
                  value: 'Moderasi Event',
                  child: Text('Moderasi & Verifikasi Event'),
                ),
                DropdownMenuItem(
                  value: 'Undangan Staf',
                  child: Text('Undangan & Hak Akses Staf'),
                ),
                DropdownMenuItem(
                  value: 'Scanner & Check-in',
                  child: Text('Kendala Pemindai / QR Check-in'),
                ),
                DropdownMenuItem(
                  value: 'Paket & Langganan',
                  child: Text('Paket & Tagihan Langganan'),
                ),
                DropdownMenuItem(
                  value: 'Lainnya',
                  child: Text('Pertanyaan Umum / Lainnya'),
                ),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _selectedCategory = val);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _subjectController,
              decoration: const InputDecoration(
                labelText: 'Subjek Keluhan *',
                hintText: 'Cth: Kendala aktivasi staf di pintu masuk',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              validator: InputValidator.required,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Rincian Penjelasan *',
                hintText: 'Jelaskan kronologi kendala selengkap mungkin...',
                border: OutlineInputBorder(),
              ),
              validator: InputValidator.required,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.send),
              label: _isSubmitting
                  ? const Text('Mengirim laporan...')
                  : const Text('Kirim Tiket Laporan'),
              onPressed: _isSubmitting ? null : _submitComplaint,
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (ReportStatusMeta.normalizeCode(status)) {
      case AppConstants.reportStatusInProgress:
        return AppTheme.warningColor;
      case AppConstants.reportStatusResolved:
        return AppTheme.successColor;
      case AppConstants.reportStatusOpen:
      default:
        return AppTheme.primaryColor;
    }
  }

  Widget _buildStatusBadge(String status) {
    final meta = ReportStatusMeta.of(status);
    final color = _getStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        meta.label,
        style: TextStyle(
          color: color,
          fontSize: AppTheme.fontSizeCaption,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Kerangka tab keluhan pada pusat bantuan: kartu keluhan dengan kode tiket,
/// status, subjek, dan waktu.
class _ComplaintsSkeleton extends StatelessWidget {
  const _ComplaintsSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat daftar keluhan',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const <Widget>[
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
          SkeletonListCard(margin: EdgeInsets.only(bottom: 10)),
        ],
      ),
    );
  }
}

