/// Organizer subscription management screen for Platform Admin (PRD Section 6.6, FR-79).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/admin/admin_subscription_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/admin/admin_subscription_service.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class SubscriptionManagementScreen extends StatefulWidget {
  const SubscriptionManagementScreen({super.key});

  @override
  State<SubscriptionManagementScreen> createState() =>
      _SubscriptionManagementScreenState();
}

class _SubscriptionManagementScreenState
    extends State<SubscriptionManagementScreen> {
  final AdminSubscriptionService _service = AdminSubscriptionService.instance;
  List<AdminSubscriptionModel> _subscriptions = [];
  bool _isLoading = true;
  String _statusFilter = 'ALL';
  String _planFilter = 'ALL';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSubscriptions();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSubscriptions() async {
    setState(() => _isLoading = true);
    try {
      final list = await _service.getSubscriptions(
        statusFilter: _statusFilter == 'ALL' ? null : _statusFilter,
        planFilter: _planFilter == 'ALL' ? null : _planFilter,
        searchQuery: _searchCtrl.text.trim(),
      );
      if (mounted) {
        setState(() {
          _subscriptions = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSuspendDialog(AdminSubscriptionModel sub) {
    final reasonCtrl = TextEditingController();
    showAppDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tangguhkan Langganan Organizer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tangguhkan akses langganan paket "${sub.planName}" milik "${sub.organizerName}"?',
              style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Alasan Penangguhan *',
                hintText: 'Misal: Menunggu konfirmasi pembayaran rekening',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              final reason = reasonCtrl.text.trim();
              if (reason.isEmpty) return;
              final messenger = ScaffoldMessenger.of(context);
              final auth = context.read<AuthProvider>();
              Navigator.pop(ctx);

              await _service.suspendSubscription(
                sub.id,
                reason: reason,
                actorId: auth.user?.id ?? 'usr-admin-01',
                actorName: auth.user?.name ?? 'Super Admin',
              );
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Langganan ${sub.organizerName} ditangguhkan.'),
                ),
              );
              _loadSubscriptions();
            },
            child: const Text('Tangguhkan'),
          ),
        ],
      ),
    );
  }

  void _showExtendDialog(AdminSubscriptionModel sub) {
    final daysCtrl = TextEditingController(text: '7');
    final reasonCtrl = TextEditingController(text: 'Kompensasi administratif');

    showAppDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Perpanjang Masa Aktif Langganan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tambah masa aktif untuk "${sub.organizerName}" (${sub.planName}).',
              style: const TextStyle(fontSize: AppTheme.fontSizeLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: daysCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Jumlah Hari Tambahan *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Alasan Penambahan *',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
              final reason = reasonCtrl.text.trim();
              if (days <= 0 || reason.isEmpty) return;

              final messenger = ScaffoldMessenger.of(context);
              final auth = context.read<AuthProvider>();
              Navigator.pop(ctx);

              await _service.extendSubscription(
                sub.id,
                days,
                reason: reason,
                actorId: auth.user?.id ?? 'usr-admin-01',
                actorName: auth.user?.name ?? 'Super Admin',
              );
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Masa aktif berhasil diperpanjang $days hari.'),
                ),
              );
              _loadSubscriptions();
            },
            child: const Text('Perpanjang'),
          ),
        ],
      ),
    );
  }

  void _showDetailHistoryModal(AdminSubscriptionModel sub) {
    showAppBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (_, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Detail Langganan & Riwayat',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '${sub.organizerName} (${sub.organizerEmail})',
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: AppTheme.fontSizeLabel,
                ),
              ),
              const Divider(height: 24),
              // Plan info
              _buildInfoRow('Paket Layanan', sub.planName),
              _buildInfoRow('Status Langganan', sub.status),
              _buildInfoRow(
                'Periode Aktif',
                '${_formatDate(sub.startDate)} s/d ${_formatDate(sub.endDate)}',
              ),
              _buildInfoRow('Sisa Waktu', '${sub.remainingDays} hari'),
              _buildInfoRow(
                'Perpanjangan Otomatis',
                sub.autoRenew ? 'Aktif' : 'Tidak Aktif',
              ),
              const SizedBox(height: 20),
              // Plan Change History (FR-79)
              const Text(
                'Riwayat Perubahan Paket:',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizeBody,
                ),
              ),
              const SizedBox(height: 8),
              if (sub.changeHistory.isEmpty)
                Text(
                  'Belum ada catatan riwayat perubahan paket.',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: AppTheme.fontSizeCaption,
                  ),
                )
              else
                ...sub.changeHistory.map(
                  (c) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.change_circle_outlined,
                      color: Color(0xFFC94426),
                    ),
                    title: Text(
                      '${c.fromPlan} → ${c.toPlan}',
                      style: const TextStyle(
                        fontSize: AppTheme.fontSizeLabel,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${c.reason}\n${_formatDate(c.changedAt)}',
                      style: const TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              // Payment History (FR-79)
              const Text(
                'Riwayat Pembayaran Paket:',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: AppTheme.fontSizeBody,
                ),
              ),
              const SizedBox(height: 8),
              if (sub.paymentHistory.isEmpty)
                Text(
                  'Belum ada riwayat pembayaran faktur.',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: AppTheme.fontSizeCaption,
                  ),
                )
              else
                ...sub.paymentHistory.map(
                  (p) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(
                        Icons.receipt_long,
                        color: Colors.green,
                      ),
                      title: Text(
                        p.invoiceNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: AppTheme.fontSizeLabel,
                        ),
                      ),
                      subtitle: Text(
                        '${p.paymentMethod} • ${_formatDate(p.paidAt)}',
                        style: const TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                        ),
                      ),
                      trailing: Text(
                        'Rp ${p.amount.toInt()}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: AppTheme.fontSizeLabel,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: AppTheme.fontSizeLabel,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) => '${dt.day}/${dt.month}/${dt.year}';

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: Column(
            children: <Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  gutter == 16 ? 8 : 16,
                  gutter,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const AdminPageHeader(
                      title: 'Manajemen Langganan Organizer',
                      subtitle:
                          'Pantau status langganan paket, perpanjang masa '
                          'aktif, dan tangguhkan langganan bermasalah.',
                    ),
                    const SizedBox(height: 14),
                    AdminSearchField(
                      controller: _searchCtrl,
                      hintText: 'Cari organizer, email, atau paket...',
                      onSubmitted: (_) => _loadSubscriptions(),
                      onClear: _loadSubscriptions,
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, inner) {
                        final stacked = inner.maxWidth < 520;
                        final statusFilter = AdminDropdownField<String>(
                          value: _statusFilter,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(
                              value: 'ALL',
                              child: Text('Semua Status'),
                            ),
                            DropdownMenuItem(
                              value: 'ACTIVE',
                              child: Text('ACTIVE'),
                            ),
                            DropdownMenuItem(
                              value: 'PENDING_PAYMENT',
                              child: Text('PENDING PAYMENT'),
                            ),
                            DropdownMenuItem(
                              value: 'EXPIRED',
                              child: Text('EXPIRED'),
                            ),
                            DropdownMenuItem(
                              value: 'SUSPENDED',
                              child: Text('SUSPENDED'),
                            ),
                            DropdownMenuItem(
                              value: 'CANCELLED',
                              child: Text('CANCELLED'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => _statusFilter = val);
                            _loadSubscriptions();
                          },
                        );
                        final planFilter = AdminDropdownField<String>(
                          value: _planFilter,
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(
                              value: 'ALL',
                              child: Text('Semua Paket'),
                            ),
                            DropdownMenuItem(
                              value: 'pkg-starter',
                              child: Text('Starter'),
                            ),
                            DropdownMenuItem(
                              value: 'pkg-pro',
                              child: Text('Professional'),
                            ),
                            DropdownMenuItem(
                              value: 'pkg-enterprise',
                              child: Text('Enterprise'),
                            ),
                          ],
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() => _planFilter = val);
                            _loadSubscriptions();
                          },
                        );
                        if (stacked) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              statusFilter,
                              const SizedBox(height: 8),
                              planFilter,
                            ],
                          );
                        }
                        return Row(
                          children: <Widget>[
                            Expanded(child: statusFilter),
                            const SizedBox(width: 10),
                            Expanded(child: planFilter),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _isLoading
                    ? const AdminLoadingView(
                        message: 'Memuat langganan organizer...',
                      )
                    : _subscriptions.isEmpty
                    ? const AdminEmptyView(
                        icon: Icons.card_membership_outlined,
                        title: 'Tidak ada data langganan organizer',
                        message:
                            'Belum ada langganan yang cocok dengan filter saat '
                            'ini.',
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 32),
                        itemCount: _subscriptions.length,
                        itemBuilder: (context, index) =>
                            _buildSubscriptionCard(_subscriptions[index]),
                      ),
              ),
            ],
          ),
        );
      },
    );

    return AdminShell(child: content);
  }

  /// Satu kartu langganan organizer pada permukaan kartu standar.
  Widget _buildSubscriptionCard(AdminSubscriptionModel sub) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.softTerracottaBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.business,
                  color: AppTheme.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      sub.organizerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTheme.fontSizeBody,
                        color: AppTheme.offBlack,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub.organizerEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        color: AppTheme.slateGray,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(sub.status),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AdminStatusChip(label: sub.planName, tone: AdminTone.brand),
              Text(
                'Berakhir: ${_formatDate(sub.endDate)} '
                '(${sub.remainingDays} hari lagi)',
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.slateGray,
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: <Widget>[
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.history, size: 16),
                label: const Text('Detail & Riwayat'),
                onPressed: () => _showDetailHistoryModal(sub),
              ),
              if (sub.isActive)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    side: const BorderSide(color: AppTheme.errorColor),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _showSuspendDialog(sub),
                  child: const Text('Tangguhkan'),
                )
              else if (sub.isSuspended)
                FilledButton(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final auth = context.read<AuthProvider>();
                    await _service.activateSubscription(
                      sub.id,
                      actorId: auth.user?.id ?? 'usr-admin-01',
                      actorName: auth.user?.name ?? 'Super Admin',
                    );
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Langganan ${sub.organizerName} telah diaktifkan '
                          'kembali.',
                        ),
                      ),
                    );
                    _loadSubscriptions();
                  },
                  child: const Text('Aktifkan'),
                ),
              IconButton(
                tooltip: 'Perpanjang Masa Aktif',
                icon: const Icon(Icons.more_time),
                onPressed: () => _showExtendDialog(sub),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final AdminTone tone;
    if (status == 'SUSPENDED') {
      tone = AdminTone.danger;
    } else if (status == 'EXPIRED') {
      tone = AdminTone.neutral;
    } else if (status == 'PENDING_PAYMENT') {
      tone = AdminTone.warning;
    } else {
      tone = AdminTone.success;
    }
    return AdminStatusChip(label: status, tone: tone);
  }
}
