/// Report management screen (admin) — PRD sections 4.10, 6.8, FR-97 s.d. FR-101.
///
/// Pusat bantuan Admin: pencarian tiket, filter, perubahan status, balasan,
/// catatan internal, dan riwayat tindak lanjut.
library;

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/report/support_report_model.dart';
import '../../../providers/report_provider.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class ReportManagementScreen extends StatefulWidget {
  const ReportManagementScreen({
    super.key,
    this.reportProvider,
    this.embedded = false,
  });

  final ReportProvider? reportProvider;

  /// `true` bila halaman dirender sebagai tab (kerangka halaman sudah
  /// disediakan `AdminTabController`).
  final bool embedded;

  @override
  State<ReportManagementScreen> createState() => _ReportManagementScreenState();
}

class _ReportManagementScreenState extends State<ReportManagementScreen> {
  late final ReportProvider _provider;

  String _statusFilter = 'all';
  String _categoryFilter = 'all';
  String _priorityFilter = 'all';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _provider = widget.reportProvider ?? ReportProvider();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _loadData() {
    _provider.loadReports(
      query: {
        'status': _statusFilter,
        'category': _categoryFilter,
        'priority': _priorityFilter,
        'search': _searchController.text.trim(),
      },
    );
  }

  void _showReportDetailModal(SupportReportModel report) {
    showAppBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _ReportDetailSheet(
        report: report,
        provider: _provider,
        onChanged: _loadData,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final reports = _provider.reports;

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: Column(
            children: <Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  gutter == 16 ? 0 : 8,
                  gutter,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const SizedBox(height: 14),
                    AdminSearchField(
                      controller: _searchController,
                      hintText: 'Cari no tiket, subjek, deskripsi, email...',
                      onSubmitted: (_) => _loadData(),
                      onClear: _loadData,
                    ),
                    const SizedBox(height: 10),
                    // Filter status/prioritas/kategori: digulir horizontal pada layar
                    // sempit agar tidak terpotong.
                    AdminFilterChipBar(
                      children: <Widget>[
                        AdminDropdownField<String>(
                          value: _statusFilter,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(
                              value: 'all',
                              child: Text('Status: Semua'),
                            ),
                            DropdownMenuItem(
                              value: AppConstants.reportStatusOpen,
                              child: Text('Status: Menunggu'),
                            ),
                            DropdownMenuItem(
                              value: AppConstants.reportStatusInProgress,
                              child: Text('Status: Sedang Ditinjau'),
                            ),
                            DropdownMenuItem(
                              value: AppConstants.reportStatusResolved,
                              child: Text('Status: Selesai'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => _statusFilter = val);
                            _loadData();
                          },
                        ),
                        AdminDropdownField<String>(
                          value: _priorityFilter,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(
                              value: 'all',
                              child: Text('Prioritas: Semua'),
                            ),
                            DropdownMenuItem(
                              value: 'urgent',
                              child: Text('Prioritas: Mendesak'),
                            ),
                            DropdownMenuItem(
                              value: 'high',
                              child: Text('Prioritas: Tinggi'),
                            ),
                            DropdownMenuItem(
                              value: 'medium',
                              child: Text('Prioritas: Sedang'),
                            ),
                            DropdownMenuItem(
                              value: 'low',
                              child: Text('Prioritas: Rendah'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => _priorityFilter = val);
                            _loadData();
                          },
                        ),
                        AdminDropdownField<String>(
                          value: _categoryFilter,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(
                              value: 'all',
                              child: Text('Kategori: Semua'),
                            ),
                            DropdownMenuItem(
                              value: 'PAYMENT',
                              child: Text('Pembayaran'),
                            ),
                            DropdownMenuItem(
                              value: 'E_TICKET',
                              child: Text('E-Tiket & QR'),
                            ),
                            DropdownMenuItem(
                              value: 'REGISTRATION',
                              child: Text('Pendaftaran'),
                            ),
                            DropdownMenuItem(
                              value: 'EVENT',
                              child: Text('Event & Moderasi'),
                            ),
                            DropdownMenuItem(
                              value: 'SCANNER',
                              child: Text('Scanner Gate'),
                            ),
                            DropdownMenuItem(
                              value: 'ACCOUNT',
                              child: Text('Akun Pengguna'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => _categoryFilter = val);
                            _loadData();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Reports List
              Expanded(
                child: _provider.isLoading
                    ? const AdminLoadingView(message: 'Memuat laporan...')
                    : _provider.error != null
                    ? AdminErrorView(
                        title: 'Gagal memuat laporan',
                        message: '${_provider.error}',
                        onRetry: _loadData,
                      )
                    : reports.isEmpty
                    ? RefreshIndicator(
                        onRefresh: () async => _loadData(),
                        child: ListView(
                          children: const <Widget>[
                            SizedBox(height: 80),
                            AdminEmptyView(
                              icon: Icons.inbox_outlined,
                              title: 'Tidak ada laporan kendala',
                              message: 'Belum ada laporan yang cocok dengan filter saat ini.',
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () async => _loadData(),
                        child: ListView.separated(
                          padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 32),
                          itemCount: reports.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) =>
                              _buildReportCard(reports[index]),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );

    if (widget.embedded) return content;
    return AdminShell(title: 'Pusat Bantuan Admin', child: content);
  }

  Widget _buildReportCard(SupportReportModel item) {
    return AdminCard(
      onTap: () => _showReportDetailModal(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      item.ticketNumber,
                      style: const TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: AppTheme.fontSizeBody,
                        color: AppTheme.offBlack,
                      ),
                    ),
                    _buildPriorityBadge(item.priority),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(item.status),
            ],
          ),
          const SizedBox(height: 8),
          if (item.subject.isNotEmpty)
            Text(
              item.subject,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: AppTheme.fontSizeBody,
                height: 1.3,
                color: AppTheme.offBlack,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            item.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              height: 1.4,
              color: AppTheme.slateGray,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              AdminStatusChip(label: item.category, dense: true),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Email: ${item.contactEmail ?? "Tanpa Akun"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.slateGray,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Dibuat: ${item.createdAt.day}/${item.createdAt.month} '
                  '${item.createdAt.hour.toString().padLeft(2, '0')}:'
                  '${item.createdAt.minute.toString().padLeft(2, '0')} • '
                  '${item.replies.length} balasan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.ashGray,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.softPeachBg,
                  foregroundColor: AppTheme.primaryColor,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: () => _showReportDetailModal(item),
                child: const Text('Detail & Tindak Lanjut'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityBadge(String priority) {
    final String label;
    final AdminTone tone;
    switch (priority.toLowerCase()) {
      case 'urgent':
        label = 'MENDESAK';
        tone = AdminTone.danger;
      case 'high':
        label = 'TINGGI';
        tone = AdminTone.warning;
      case 'medium':
        label = 'SEDANG';
        tone = AdminTone.brand;
      default:
        label = priority.toLowerCase() == 'low'
            ? 'RENDAH'
            : priority.toUpperCase();
        tone = AdminTone.neutral;
    }
    return AdminStatusChip(label: label, tone: tone, dense: true);
  }

  Widget _buildStatusBadge(String status) {
    final meta = ReportStatusMeta.of(status);
    final AdminTone tone;
    switch (meta.code) {
      case AppConstants.reportStatusInProgress:
        tone = AdminTone.warning;
      case AppConstants.reportStatusResolved:
        tone = AdminTone.success;
      case AppConstants.reportStatusOpen:
      default:
        tone = AdminTone.brand;
    }
    return AdminStatusChip(label: meta.label, tone: tone);
  }
}

/// Sheet detail komprehensif untuk resolusi tiket kendala Admin.
class _ReportDetailSheet extends StatefulWidget {
  const _ReportDetailSheet({
    required this.report,
    required this.provider,
    required this.onChanged,
  });

  final SupportReportModel report;
  final ReportProvider provider;
  final VoidCallback onChanged;

  @override
  State<_ReportDetailSheet> createState() => _ReportDetailSheetState();
}

class _ReportDetailSheetState extends State<_ReportDetailSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late String _currentStatus;
  late String _currentPriority;
  final TextEditingController _replyController = TextEditingController();
  final TextEditingController _internalNoteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _currentStatus = ReportStatusMeta.normalizeCode(widget.report.status);
    _currentPriority = widget.report.priority.trim().toLowerCase();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _replyController.dispose();
    _internalNoteController.dispose();
    super.dispose();
  }

  Future<void> _updateStatus(String newStatus) async {
    final previous = _currentStatus;
    setState(() => _currentStatus = newStatus);
    final ok = await widget.provider.updateStatus(
      reportId: widget.report.id,
      status: newStatus,
      note: ReportStatusMeta.of(newStatus).description,
      handledBy: 'Admin Platform',
    );
    if (!mounted) return;
    if (ok) {
      widget.onChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status diubah menjadi ${ReportStatusMeta.of(newStatus).label}.',
          ),
        ),
      );
    } else {
      setState(() => _currentStatus = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mengubah status: ${widget.provider.error ?? "Terjadi kesalahan"}',
          ),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  Future<void> _updatePriority(String newPriority) async {
    setState(() => _currentPriority = newPriority);
    await widget.provider.updatePriority(
      reportId: widget.report.id,
      priority: newPriority,
      handledBy: 'Admin Platform',
    );
    widget.onChanged();
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty) return;
    final ok = await widget.provider.addReply(
      reportId: widget.report.id,
      message: text,
      senderName: 'Admin Platform',
      senderRole: 'Admin Platform',
    );
    if (!mounted) return;
    if (ok) {
      _replyController.clear();
      widget.onChanged();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Balasan/komentar berhasil dikirim ke Organizer.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal mengirim balasan: ${widget.provider.error ?? "Terjadi kesalahan"}',
          ),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  Future<void> _sendInternalNote() async {
    final text = _internalNoteController.text.trim();
    if (text.isEmpty) return;
    _internalNoteController.clear();
    await widget.provider.addInternalNote(
      reportId: widget.report.id,
      note: text,
      authorName: 'Admin Platform',
    );
    widget.onChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.provider,
      builder: (context, _) {
        final currentReport = widget.provider.reports.firstWhere(
          (r) => r.id == widget.report.id,
          orElse: () => widget.report,
        );

        return DraggableScrollableSheet(
          initialChildSize: 0.9,
          minChildSize: 0.5,
          maxChildSize: 0.96,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                // Modal Top Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.support_agent, color: Color(0xFFC94426)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentReport.ticketNumber,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: AppTheme.fontSizeBodyLarge,
                              ),
                            ),
                            Text(
                              'Token Status: ${currentReport.statusToken ?? "-"}',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeCaption,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),

                // Status & Priority Quick Change
                Container(
                  color: Colors.grey.shade50,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _currentStatus,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Status Laporan',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: AppConstants.reportStatusOpen,
                                  child: Text(
                                    'Menunggu',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: AppConstants.reportStatusInProgress,
                                  child: Text(
                                    'Sedang Ditinjau',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: AppConstants.reportStatusResolved,
                                  child: Text(
                                    'Selesai',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) _updateStatus(val);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _currentPriority,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Prioritas',
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'urgent',
                                  child: Text(
                                    'Mendesak',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'high',
                                  child: Text(
                                    'Tinggi',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'medium',
                                  child: Text(
                                    'Sedang',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'low',
                                  child: Text(
                                    'Rendah',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              onChanged: (val) {
                                if (val != null) _updatePriority(val);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ReportStatusMeta.of(_currentStatus).description,
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),

                // Tab bar
                TabBar(
                  controller: _tabController,
                  tabs: [
                    Tab(text: 'Percakapan (${currentReport.replies.length})'),
                    Tab(
                      text:
                          'Internal Notes (${currentReport.internalNotes.length})',
                    ),
                    Tab(text: 'Riwayat (${currentReport.activities.length})'),
                  ],
                ),

                // Tab View Body
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 1: Percakapan Publik
                      _buildRepliesTab(currentReport),

                      // Tab 2: Catatan Internal (Strictly Admin Only)
                      _buildInternalNotesTab(currentReport),

                      // Tab 3: Riwayat Aktivitas
                      _buildActivitiesTab(currentReport),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildRepliesTab(SupportReportModel report) {
    return Column(
      children: [
        // Original Problem Box
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.blue.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Masalah: ${report.subject.isNotEmpty ? report.subject : report.category}',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizeLabel,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                report.description,
                style: const TextStyle(fontSize: AppTheme.fontSizeCaption),
              ),
              const SizedBox(height: 6),
              Text(
                'Oleh: ${report.contactEmail ?? "Tamu"} • Referensi: '
                '${report.orderReference.isNotEmpty ? report.orderReference : "-"}',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: Colors.blue.shade800,
                ),
              ),
            ],
          ),
        ),

        // Replies List
        Expanded(
          child: report.replies.isEmpty
              ? const Center(child: Text('Belum ada balasan kepada pelapor.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: report.replies.length,
                  itemBuilder: (context, index) {
                    final rep = report.replies[index];
                    final isAdmin = rep.senderRole == 'Admin Platform';
                    return Align(
                      alignment: isAdmin
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.75,
                        ),
                        decoration: BoxDecoration(
                          color: isAdmin
                              ? const Color(0xFFFDF3F1)
                              : const Color(0xFFEAEAEA),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E2E2)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${rep.senderName} (${rep.senderRole})',
                              style: TextStyle(
                                fontSize: AppTheme.fontSizeCaption,
                                fontWeight: FontWeight.w600,
                                color: isAdmin
                                    ? const Color(0xFFC94426)
                                    : const Color(0xFF181818),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              rep.message,
                              style: const TextStyle(
                                fontSize: AppTheme.fontSizeLabel,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Text(
                                '${rep.createdAt.hour.toString().padLeft(2, '0')}:${rep.createdAt.minute.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  fontSize: AppTheme.fontSizeMicro,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Reply Input
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _replyController,
                  decoration: const InputDecoration(
                    hintText: 'Tulis balasan publik ke pelapor...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _sendReply, child: const Text('Kirim')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInternalNotesTab(SupportReportModel report) {
    return Column(
      children: [
        // Warning Banner (FR-101 compliance)
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.shade300),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline, color: Colors.amber, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Catatan internal ini STRICTLY PRIVAT untuk admin dan tidak dapat diakses oleh pelapor/penyelenggara (FR-101).',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Notes List
        Expanded(
          child: report.internalNotes.isEmpty
              ? const Center(child: Text('Belum ada catatan internal.'))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: report.internalNotes.length,
                  itemBuilder: (context, index) {
                    final note = report.internalNotes[index];
                    return Card(
                      color: Colors.yellow.shade50,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.amber.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  note.authorName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: AppTheme.fontSizeCaption,
                                  ),
                                ),
                                Text(
                                  '${note.createdAt.day}/${note.createdAt.month} ${note.createdAt.hour.toString().padLeft(2, '0')}:${note.createdAt.minute.toString().padLeft(2, '0')}',
                                  style: const TextStyle(
                                    fontSize: AppTheme.fontSizeMicro,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              note.note,
                              style: const TextStyle(
                                fontSize: AppTheme.fontSizeLabel,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Internal Note Input
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _internalNoteController,
                  decoration: const InputDecoration(
                    hintText: 'Tambah catatan internal admin...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _sendInternalNote,
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActivitiesTab(SupportReportModel report) {
    if (report.activities.isEmpty) {
      return const Center(child: Text('Belum ada riwayat aktivitas.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: report.activities.length,
      separatorBuilder: (_, _) => const Divider(height: 16),
      itemBuilder: (context, index) {
        final act = report.activities[index];
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(
              radius: 14,
              child: Icon(Icons.history, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    act.action,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: AppTheme.fontSizeLabel,
                    ),
                  ),
                  if (act.note != null && act.note!.isNotEmpty)
                    Text(
                      act.note!,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${act.staffName ?? "Sistem"} • ${act.createdAt.day}/${act.createdAt.month} ${act.createdAt.hour.toString().padLeft(2, '0')}:${act.createdAt.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      fontSize: AppTheme.fontSizeMicro,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
