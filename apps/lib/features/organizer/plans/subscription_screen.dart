/// Organizer subscription packages and transaction history screen (FR-76–79).
///
/// Overview of active plan, features, event and ticket limits, upgrade simulation,
/// and transaction invoice history without processing real monetary payments.
library;

import 'package:flutter/material.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/navigation/app_dialogs.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import '../../../routes/app_routes.dart';
import '../../../services/organizer_plans/organizer_plans_service.dart';
import '../events/widgets/organizer_feedback_view.dart';
import '../shell/organizer_shell.dart';
import 'subscription_payment_screen.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, this.initialTab = 0, this.service});

  final int initialTab;
  final OrganizerPlansService? service;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final OrganizerPlansService _service;

  OrganizerSubscriptionModel? _subscription;
  OrganizerQuotaUsageModel? _quotaUsage;
  List<OrganizerPlanModel> _plans = [];
  List<PlanTransactionModel> _transactions = [];
  bool _isLoading = true;
  String? _loadError;
  bool _isChangingPlan = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? OrganizerPlansService.instance;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab,
    );
    _loadData();
  }

  String _errorMessage(Object error) {
    if (error is AppException) return error.message;
    if (error is FormatException) return error.message;
    return error.toString();
  }

  String _formatCurrency(double amount) {
    final whole = amount.truncate().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
    final cents = (amount - amount.truncate()).abs().toStringAsFixed(2).substring(2);
    return 'Rp $whole${cents == '00' ? '' : ',$cents'}';
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final sub = await _service.getCurrentSubscription();
      final plans = await _service.getAvailablePlans();
      final trxs = await _service.getTransactionHistory();
      // Sisa kuota event juga ditampilkan saat belum ada langganan (tier gratis).
      final usage = sub == null ? await _service.getQuotaUsage() : null;
      if (!mounted) return;
      setState(() {
        _subscription = sub;
        _quotaUsage = usage;
        _plans = plans;
        _transactions = trxs;
      });
    } catch (error) {
      if (mounted) setState(() => _loadError = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openPaymentScreen(
    String paymentId, {
    SubscriptionPaymentModel? initialPayment,
  }) async {
    ScaffoldMessenger.of(context).clearSnackBars();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => SubscriptionPaymentScreen(
          paymentId: paymentId,
          initialPayment: initialPayment,
          service: _service,
        ),
      ),
    );
    if (!mounted) return;
    await _loadData();
  }

  void _showUpgradeDialog(OrganizerPlanModel plan) {
    final isPaidPlan = plan.price > 0;
    showAppDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.upgrade, color: AppTheme.primaryColor),
            const SizedBox(width: 8),
            Expanded(child: Text('Pilih Paket ${plan.name}')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Biaya: ${plan.priceDescription}'),
              const SizedBox(height: 4),
              Text(
                plan.limitLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (plan.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(plan.description),
              ],
              const SizedBox(height: 12),
              Text(
                isPaidPlan
                    ? 'Invoice pembayaran Virtual Account (simulasi) sebesar ${_formatCurrency(plan.price)} akan dibuat. Paket aktif setelah simulasi pembayaran berhasil.'
                    : 'Paket gratis ini akan langsung aktif tanpa biaya penagihan.',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.neutralStrong,
                ),
              ),
              const SizedBox(height: 12),
              if (plan.features.isNotEmpty) ...[
                const Text('Keuntungan paket:'),
                ...plan.features.map(
                  (feature) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.check, size: 14, color: Colors.green),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            feature,
                            style: const TextStyle(
                              fontSize: AppTheme.fontSizeCaption,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ] else
                Text(
                  'Belum ada benefit tambahan yang dikonfigurasi.',
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeCaption,
                    color: AppTheme.neutralStrong,
                  ),
                ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Batal', maxLines: 1),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: _isChangingPlan
                        ? null
                        : () async {
                            setState(() => _isChangingPlan = true);
                            Navigator.pop(ctx);
                            final messenger = ScaffoldMessenger.of(context);
                            try {
                              final result = await _service.subscribePlan(plan.id);
                              if (!mounted) return;
                              if (result.requiresPayment &&
                                  result.payment != null) {
                                await _openPaymentScreen(
                                  result.payment!.id,
                                  initialPayment: result.payment,
                                );
                                return;
                              }
                              messenger
                                ..clearSnackBars()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Paket ${plan.name} berhasil diaktifkan.',
                                    ),
                                    backgroundColor: Colors.green.shade800,
                                  ),
                                );
                              await _loadData();
                            } catch (error) {
                              if (mounted) {
                                messenger
                                  ..clearSnackBars()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Paket gagal diproses: ${_errorMessage(error)}',
                                      ),
                                    ),
                                  );
                              }
                            } finally {
                              if (mounted) {
                                setState(() => _isChangingPlan = false);
                              }
                            }
                          },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isPaidPlan ? 'Lanjut ke Pembayaran' : 'Aktifkan Paket',
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OrganizerShell(
      currentRoute: AppRoutes.organizerPlans,
      title: 'Paket & Langganan',
      child: _isLoading
          ? const _SubscriptionSkeleton()
          : _loadError != null
          ? OrganizerErrorView(message: _loadError!, onRetry: _loadData)
          : Column(
              children: [
                TabBar(
                  controller: _tabController,
                  tabs: const [
                    Tab(icon: Icon(Icons.stars), text: 'Paket & Fitur'),
                    Tab(
                      icon: Icon(Icons.receipt_long),
                      text: 'Riwayat Transaksi',
                    ),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [_buildPlansTab(), _buildTransactionsTab()],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildPlansTab() {
    if (_plans.isEmpty) {
      return const OrganizerEmptyView(
        title: 'Paket belum tersedia',
        description: 'Belum ada paket yang dapat ditampilkan.',
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Current Subscription Banner
          if (_subscription != null) ...[
            _buildSubscriptionStatusCard(_subscription!),
            if (_subscription!.pendingPayment != null &&
                (_subscription!.pendingPayment!.status == 'pending' ||
                    _subscription!.pendingPayment!.status == 'failed')) ...[
              const SizedBox(height: 12),
              _buildPendingPaymentCard(_subscription!.pendingPayment!),
            ],
          ] else if (_quotaUsage != null && _quotaUsage!.isEventQuotaBased)
            _buildFreeTierQuotaCard(_quotaUsage!)
          else
            Card(
              color: AppTheme.neutralSoft,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: AppTheme.subtleGray),
              ),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Anda belum memiliki paket langganan aktif. Pilih paket di bawah untuk memulai.',
                ),
              ),
            ),

          const SizedBox(height: 20),
          Text(
            'Pilihan Paket Penyelenggara Acara:',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),

          // Plan comparison cards
          ..._plans.map((p) {
            final isCurrent =
                _subscription?.status == 'active' &&
                _subscription?.planId == p.id;
            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              elevation: 0,
              color: AppTheme.pureWhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isCurrent
                      ? AppTheme.primaryColor
                      : AppTheme.subtleGray,
                  width: isCurrent ? 2 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            p.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeCardHeading,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.offBlack,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppTheme.softTerracottaBg
                                : AppTheme.warmLightGray,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isCurrent ? 'PAKET ANDA' : p.badge,
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeCaption,
                              fontWeight: FontWeight.w600,
                              color: isCurrent
                                  ? AppTheme.primaryColor
                                  : AppTheme.slateGray,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _buildPlanModeBadge(p),
                    const SizedBox(height: 10),
                    Text(
                      p.priceLabel,
                      style: TextStyle(
                        fontSize: AppTheme.fontSizeBodyLarge,
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          p.isEventQuotaBased
                              ? Icons.event_available
                              : Icons.calendar_month,
                          size: 16,
                          color: AppTheme.primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            p.limitLabel,
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeLabel,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.offBlack,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (p.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        p.description,
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: AppTheme.slateGray,
                        ),
                      ),
                    ],
                    const Divider(height: 20),
                    ...p.features.map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: Colors.green,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                f,
                                style: const TextStyle(
                                  fontSize: AppTheme.fontSizeLabel,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (p.features.isEmpty)
                      Text(
                        'Belum ada benefit tambahan yang dikonfigurasi.',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: AppTheme.neutralStrong,
                        ),
                      ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: isCurrent ? null : () => _showUpgradeDialog(p),
                      child: Text(
                        isCurrent ? 'Sedang Digunakan' : 'Pilih Paket Ini',
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  /// Kartu pemakaian kuota tier gratis (belum ada langganan aktif).
  Widget _buildFreeTierQuotaCard(OrganizerQuotaUsageModel usage) {
    final quota = usage.eventsQuota ?? 0;
    final used = usage.eventsUsed;
    final remaining = usage.eventsRemaining ?? (quota - used);
    final exhausted = remaining <= 0;
    return Card(
      key: const Key('subscription-free-tier-quota'),
      color: AppTheme.neutralSoft,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppTheme.subtleGray),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.event_available, size: 18, color: AppTheme.primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Paket ${usage.planName.isEmpty ? 'Gratis' : usage.planName}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Kuota event terpakai: $used dari $quota • sisa '
              '${remaining < 0 ? 0 : remaining} event',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.neutralStrong,
              ),
            ),
            if (quota > 0) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: used / quota,
                  minHeight: 6,
                  backgroundColor: AppTheme.warmLightGray,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    exhausted ? AppTheme.errorColor : AppTheme.primaryColor,
                  ),
                ),
              ),
            ],
            if (exhausted) ...[
              const SizedBox(height: 6),
              Text(
                'Kuota event gratis habis. Pilih paket di bawah untuk membuat '
                'event baru.',
                style: TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.errorColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Badge jenis paket: pembeda visual mekanisme waktu vs kuota event.
  Widget _buildPlanModeBadge(OrganizerPlanModel plan) {
    final isQuota = plan.isEventQuotaBased;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isQuota ? AppTheme.softGreenBg : AppTheme.softTerracottaBg,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isQuota ? Icons.event_available : Icons.calendar_month,
                size: 12,
                color: isQuota ? AppTheme.successColor : AppTheme.primaryColor,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  plan.billingModeLabel,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: AppTheme.fontSizeMicro,
                    fontWeight: FontWeight.w700,
                    color:
                        isQuota ? AppTheme.successColor : AppTheme.primaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsTab() {
    if (_transactions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 12),
            const Text('Belum ada riwayat transaksi paket.'),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16.0),
      itemCount: _transactions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final trx = _transactions[index];
        final isPaid = trx.status == 'paid' || trx.status == 'success';
        final isPending = trx.status == 'pending';
        final badgeBg = isPaid
            ? Colors.green.shade50
            : isPending
            ? Colors.amber.shade50
            : Colors.red.shade50;
        final badgeFg = isPaid
            ? Colors.green.shade800
            : isPending
            ? Colors.amber.shade900
            : Colors.red.shade800;

        return Card(
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      backgroundColor: Colors.teal,
                      child: Icon(Icons.receipt, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trx.planName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${trx.invoiceNumber}\n${trx.paymentMethod} • ${trx.transactionDate.day}/${trx.transactionDate.month}/${trx.transactionDate.year}',
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeCaption,
                              color: AppTheme.slateGray,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatCurrency(trx.amount),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: AppTheme.fontSizeBody,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            trx.status.toUpperCase(),
                            style: TextStyle(
                              fontSize: AppTheme.fontSizeMicro,
                              color: badgeFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (trx.isPayable) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonalIcon(
                      onPressed: () => _openPaymentScreen(
                        trx.id,
                        initialPayment: SubscriptionPaymentModel(
                          id: trx.id,
                          subscriptionId: trx.subscriptionId,
                          invoiceNumber: trx.invoiceNumber,
                          planName: trx.planName,
                          amount: trx.amount,
                          paymentMethod: trx.paymentMethod,
                          status: trx.status,
                          virtualAccountNumber: trx.virtualAccountNumber,
                          vaBank: trx.vaBank,
                          expiresAt: trx.expiresAt,
                          createdAt: trx.transactionDate,
                        ),
                      ),
                      icon: const Icon(Icons.payment, size: 16),
                      label: Text(
                        isPending ? 'Bayar Sekarang' : 'Coba Bayar Lagi',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSubscriptionStatusCard(OrganizerSubscriptionModel sub) {
    final (badgeLabel, badgeColor, prefixLabel) = switch (sub.status) {
      'active' => ('AKTIF', Colors.green, 'Paket Aktif'),
      'pending_payment' => (
        'MENUNGGU BAYAR',
        Colors.amber.shade800,
        'Paket Dipilih',
      ),
      'suspended' => ('DITANGGUHKAN', Colors.red.shade700, 'Status Paket'),
      'expired' => ('KEDALUWARSA', Colors.grey.shade700, 'Status Paket'),
      _ => (sub.status.toUpperCase(), Colors.grey.shade700, 'Status Paket'),
    };
    final remaining = sub.remainingDays;
    final quotaBased = sub.isEventQuotaBased && sub.quota > 0;
    final remainingText = sub.status == 'pending_payment'
        ? 'Menunggu konfirmasi pembayaran simulasi'
        : quotaBased
        ? 'Kuota event terpakai: ${sub.eventsUsed} dari ${sub.quota} • '
              'sisa ${sub.eventsRemaining} event'
        : remaining >= 0
        ? 'Sisa masa aktif: $remaining hari (hingga ${sub.endDate.day}/${sub.endDate.month}/${sub.endDate.year})'
        : 'Masa aktif berakhir pada ${sub.endDate.day}/${sub.endDate.month}/${sub.endDate.year}';

    // Cari harga paket dari daftar paket yang tersedia.
    final currentPlan = sub.planDetails?.id == sub.planId
        ? sub.planDetails!
        : _plans.firstWhere(
            (plan) => plan.id == sub.planId,
            orElse: () => OrganizerPlanModel(
              id: sub.planId,
              name: sub.planName,
              badge: '',
              price: 0,
              features: const [],
              maxActiveEvents: 0,
              maxTicketsPerEvent: 0,
              allowExport: false,
              allowCustomBranding: false,
            ),
          );
    final hasPrice = sub.planDetails != null ||
        _plans.any((plan) => plan.id == sub.planId);

    return Card(
      color: AppTheme.softTerracottaBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppTheme.subtleGray),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppTheme.primaryColor,
              child: const Icon(Icons.verified, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$prefixLabel: ${sub.planName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: AppTheme.fontSizeBodyLarge,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badgeLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: AppTheme.fontSizeMicro,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (hasPrice)
                        Text(
                          currentPlan.priceDescription,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: AppTheme.fontSizeCaption,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    remainingText,
                    style: TextStyle(
                      fontSize: AppTheme.fontSizeCaption,
                      color: AppTheme.neutralStrong,
                    ),
                  ),
                  if (quotaBased) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        key: const Key('subscription-quota-progress'),
                        value: sub.eventsUsed / sub.quota,
                        minHeight: 6,
                        backgroundColor: AppTheme.warmLightGray,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          sub.eventsRemaining == 0
                              ? AppTheme.errorColor
                              : AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    if (sub.eventsRemaining == 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Kuota event habis. Pilih paket lain untuk membuat event baru.',
                        style: TextStyle(
                          fontSize: AppTheme.fontSizeCaption,
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingPaymentCard(SubscriptionPaymentModel pending) {
    final isFailed = pending.status == 'failed';
    return Card(
      color: isFailed ? AppTheme.softRedBg : AppTheme.softAmberBg,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: (isFailed ? AppTheme.errorColor : Colors.amber.shade700)
              .withValues(alpha: 0.4),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isFailed
                  ? 'Pembayaran Upgrade Sebelumnya Gagal'
                  : 'Menunggu Pembayaran Paket ${pending.planName}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Invoice ${pending.invoiceNumber} • ${_formatCurrency(pending.amount)}',
              style: TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                color: AppTheme.neutralStrong,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const Key('subscription-continue-payment'),
              onPressed: () => _openPaymentScreen(
                pending.id,
                initialPayment: pending,
              ),
              icon: const Icon(Icons.payment, size: 16),
              label: Text(isFailed ? 'Coba Bayar Lagi' : 'Lanjutkan Pembayaran'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kerangka halaman paket & langganan: tab, kartu paket aktif, lalu daftar
/// kartu perbandingan paket.
class _SubscriptionSkeleton extends StatelessWidget {
  const _SubscriptionSkeleton();

  @override
  Widget build(BuildContext context) {
    return SkeletonBlock(
      label: 'Memuat paket langganan',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: const <Widget>[
              Expanded(child: SkeletonLine(height: 14)),
              SizedBox(width: 16),
              Expanded(child: SkeletonLine(height: 14)),
            ],
          ),
          const SizedBox(height: 20),
          const SkeletonCard(
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    SkeletonLine(width: 118, height: 16),
                    Spacer(),
                    SkeletonPill(width: 82, height: 22),
                  ],
                ),
                SizedBox(height: 18),
                SkeletonLine(height: 12, widthFactor: 0.72),
                SizedBox(height: 10),
                SkeletonLine(height: 12, widthFactor: 0.5),
                SizedBox(height: 20),
                SkeletonBox(height: 44, width: double.infinity, radius: 12),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonLine(width: 104, height: 16),
                SizedBox(height: 16),
                SkeletonText(lines: 4, lastLineFactor: 0.55),
                SizedBox(height: 18),
                SkeletonBox(height: 44, width: double.infinity, radius: 12),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonLine(width: 104, height: 16),
                SizedBox(height: 16),
                SkeletonText(lines: 3, lastLineFactor: 0.6),
                SizedBox(height: 18),
                SkeletonBox(height: 44, width: double.infinity, radius: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

