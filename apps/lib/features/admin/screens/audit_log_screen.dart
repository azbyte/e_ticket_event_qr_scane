/// Administrative audit log viewer screen (PRD Section 6.11, FR-104, FR-105, FR-106).
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/admin/admin_audit_log_model.dart';
import '../../../services/admin/admin_audit_log_service.dart';
import '../shell/admin_content_frame.dart';
import '../shell/admin_shell.dart';
import '../shell/admin_surface.dart';
import '../shell/admin_widgets.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final AdminAuditLogService _auditService = AdminAuditLogService.instance;
  List<AdminAuditLogEntry> _logs = [];
  bool _isLoading = true;
  String _entityFilter = 'ALL';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    try {
      final list = await _auditService.getAuditLogs(
        entityFilter: _entityFilter == 'ALL' ? null : _entityFilter,
        searchQuery: _searchCtrl.text.trim(),
      );
      if (mounted) {
        setState(() {
          _logs = list;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AdminSurface.gutterFor(constraints.maxWidth);
        return AdminContentFrame(
          child: Column(
            children: <Widget>[
              // Judul, pencarian, dan filter entitas.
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
                      title: 'Audit Log Tindakan Admin',
                      subtitle:
                          'Riwayat tindakan admin pada event, akun, paket, '
                          'langganan, dan pengaturan platform.',
                    ),
                    const SizedBox(height: 14),
                    AdminSearchField(
                      controller: _searchCtrl,
                      hintText: 'Cari tindakan, aktor, ID entitas, alasan...',
                      onSubmitted: (_) => _loadLogs(),
                      onClear: _loadLogs,
                    ),
                    const SizedBox(height: 10),
                    AdminFilterChipBar(
                      children: <Widget>[
                        _buildFilterChip('Semua Entitas', 'ALL'),
                        _buildFilterChip('Event', 'EVENT'),
                        _buildFilterChip('Akun User', 'USER'),
                        _buildFilterChip('Paket', 'PACKAGE'),
                        _buildFilterChip('Langganan', 'SUBSCRIPTION'),
                        _buildFilterChip('Pengaturan', 'SETTINGS'),
                      ],
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _isLoading
                    ? const AdminLoadingView(message: 'Memuat audit log...')
                    : _logs.isEmpty
                    ? const AdminEmptyView(
                        icon: Icons.history_toggle_off,
                        title: 'Tidak ada catatan audit log',
                        message:
                            'Belum ada tindakan yang cocok dengan filter atau '
                            'kata kunci saat ini.',
                      )
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(gutter, 4, gutter, 32),
                        itemCount: _logs.length,
                        itemBuilder: (context, index) =>
                            _buildLogCard(_logs[index]),
                      ),
              ),
            ],
          ),
        );
      },
    );

    return AdminShell(child: content);
  }

  /// Satu entri audit log pada permukaan kartu standar.
  Widget _buildLogCard(AdminAuditLogEntry log) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildActionIcon(log.action),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        _buildActionBadge(log.action),
                        Text(
                          log.entityType,
                          style: const TextStyle(
                            color: AppTheme.slateGray,
                            fontSize: AppTheme.fontSizeCaption,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      log.details ?? log.action,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: AppTheme.fontSizeLabel,
                        height: 1.35,
                        color: AppTheme.offBlack,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatDate(log.timestamp),
                style: const TextStyle(
                  fontSize: AppTheme.fontSizeCaption,
                  color: AppTheme.ashGray,
                ),
              ),
            ],
          ),
          if (log.reason != null && log.reason!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.softAmberBg.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline,
                      size: 14,
                      color: AppTheme.warningColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Alasan: ${log.reason}',
                      style: const TextStyle(
                        fontSize: AppTheme.fontSizeCaption,
                        height: 1.35,
                        color: AppTheme.warningColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Divider(height: 20),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Aktor: ${log.actorName} (${log.actorRole})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.slateGray,
                    fontSize: AppTheme.fontSizeCaption,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'ID: ${log.entityId}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.ashGray,
                  fontFamily: 'monospace',
                  fontSize: AppTheme.fontSizeCaption,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    return AdminFilterChip(
      label: label,
      selected: _entityFilter == value,
      onSelected: (val) {
        if (val) {
          setState(() => _entityFilter = value);
          _loadLogs();
        }
      },
    );
  }

  Widget _buildActionIcon(String action) {
    IconData icon = Icons.check_circle_outline;
    Color color = AppTheme.successColor;

    if (action.contains('SUSPEND') ||
        action.contains('DEACTIVATE') ||
        action.contains('REJECT')) {
      icon = Icons.cancel_outlined;
      color = AppTheme.errorColor;
    } else if (action.contains('FEE') || action.contains('SETTINGS')) {
      icon = Icons.settings_outlined;
      color = AppTheme.warningColor;
    } else if (action.contains('PACKAGE')) {
      icon = Icons.inventory_2_outlined;
      color = AppTheme.primaryColor;
    }

    final (Color background, _) = (color.withValues(alpha: 0.10), color);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: 18),
    );
  }

  Widget _buildActionBadge(String action) {
    final AdminTone tone;
    if (action.contains('SUSPEND') || action.contains('REJECT')) {
      tone = AdminTone.danger;
    } else if (action.contains('SETTINGS') || action.contains('FEE')) {
      tone = AdminTone.warning;
    } else if (action.contains('PACKAGE')) {
      tone = AdminTone.brand;
    } else {
      tone = AdminTone.success;
    }

    return AdminStatusChip(label: action, tone: tone, dense: true);
  }
}
