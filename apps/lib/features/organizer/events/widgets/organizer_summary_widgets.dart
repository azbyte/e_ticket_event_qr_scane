/// Widget ringkasan untuk tab Ringkasan event dan pratinjau publik.
///
/// Semua angka berasal dari fixture lokal (simulasi) dan tidak mengklaim
/// pendapatan platform, fee, maupun komisi (PRD 7.3).
library;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_utils.dart' as core;
import '../../../../services/organizer_events/organizer_event_contract.dart';

/// Utilitas format tampilan untuk layar Event Organizer.
///
/// Ditulis manual (tanpa paket `intl`) agar tidak menambah dependency proyek.
class OrganizerFormatters {
  OrganizerFormatters._();

  /// Format rupiah sederhana, mis. `250000` → `Rp 250.000`.
  static String rupiah(double value) {
    final rounded = value.round();
    final digits = rounded.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '${rounded < 0 ? '-' : ''}Rp $buffer';
  }

  /// Format angka ribuan sederhana, mis. `1200` → `1.200`.
  static String thousands(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return '${value < 0 ? '-' : ''}$buffer';
  }
}

/// Satu kotak statistik.
class OrganizerStatTile extends StatelessWidget {
  const OrganizerStatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppTheme.pureWhite,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppTheme.scrim.withValues(alpha: 0.06)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 20, color: color ?? AppTheme.primaryColor),
        const SizedBox(height: 10),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            color: AppTheme.slateGray,
          ),
        ),
      ],
    ),
  );
}

/// Grid statistik responsif: 2 kolom pada layar sempit, 4 kolom pada layar lebar.
class OrganizerStatGrid extends StatelessWidget {
  const OrganizerStatGrid({super.key, required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 720 ? 4 : 2;
      const spacing = 12.0;
      final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: <Widget>[
          for (final tile in tiles) SizedBox(width: width, child: tile),
        ],
      );
    },
  );
}

/// Grafik batang aktivitas penjualan dan check-in harian (7 hari terakhir).
class OrganizerMiniBarChart extends StatefulWidget {
  const OrganizerMiniBarChart({
    super.key,
    required this.series,
    this.barColor,
    this.height = 140,
    this.emptyMessage = 'Belum ada data grafik untuk event ini.',
  });

  final List<OrganizerEventSalesPoint> series;
  final Color? barColor;
  final double height;
  final String emptyMessage;

  @override
  State<OrganizerMiniBarChart> createState() => _OrganizerMiniBarChartState();
}

class _OrganizerMiniBarChartState extends State<OrganizerMiniBarChart> {
  static const List<String> _shortMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agt',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant OrganizerMiniBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex != null && _selectedIndex! >= widget.series.length) {
      _selectedIndex = null;
    }
  }

  static String _shortDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day} ${_shortMonths[local.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final series = widget.series;
    if (series.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.scrim.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          widget.emptyMessage,
          style: TextStyle(
            fontSize: AppTheme.fontSizeCaption,
            color: AppTheme.slateGray,
          ),
        ),
      );
    }

    var totalTickets = 0;
    var totalCheckIns = 0;
    var maxValue = 0;
    for (final point in series) {
      totalTickets += point.tickets;
      totalCheckIns += point.checkIns;
      if (point.tickets > maxValue) maxValue = point.tickets;
      if (point.checkIns > maxValue) maxValue = point.checkIns;
    }

    final selectedPoint = _selectedIndex != null
        ? series[_selectedIndex!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _LegendDot(
              color: widget.barColor ?? AppTheme.primaryColor,
              label: 'Terjual (${OrganizerFormatters.thousands(totalTickets)})',
            ),
            _LegendDot(
              color: AppTheme.successColor,
              label:
                  'Check-in (${OrganizerFormatters.thousands(totalCheckIns)})',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: widget.height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (var i = 0; i < series.length; i++)
                Expanded(
                  child: _ChartDayColumn(
                    point: series[i],
                    dateLabel: _shortDate(series[i].date),
                    fullDateLabel: core.DateUtils.formatDate(series[i].date),
                    maxValue: maxValue,
                    barColor: widget.barColor ?? AppTheme.primaryColor,
                    selected: _selectedIndex == i,
                    onTap: () => setState(() {
                      _selectedIndex = _selectedIndex == i ? null : i;
                    }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selectedPoint != null
                ? AppTheme.softTerracottaBg
                : AppTheme.surfaceColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selectedPoint != null
                  ? (widget.barColor ?? AppTheme.primaryColor)
                        .withValues(alpha: 0.35)
                  : AppTheme.subtleGray,
            ),
          ),
          child: Text(
            selectedPoint != null
                ? '${core.DateUtils.formatDate(selectedPoint.date)}: '
                      '${selectedPoint.tickets} terjual · '
                      '${selectedPoint.checkIns} check-in'
                : totalTickets == 0 && totalCheckIns == 0
                ? 'Belum ada transaksi pada periode ini. Ketuk batang untuk detail.'
                : 'Ketuk salah satu hari untuk melihat rincian penjualan & check-in.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              fontWeight: selectedPoint != null
                  ? FontWeight.w600
                  : FontWeight.w400,
              color: selectedPoint != null
                  ? AppTheme.offBlack
                  : AppTheme.slateGray,
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Text(
        label,
        style: TextStyle(
          fontSize: AppTheme.fontSizeCaption,
          fontWeight: FontWeight.w600,
          color: AppTheme.offBlack,
        ),
      ),
    ],
  );
}

class _ChartDayColumn extends StatelessWidget {
  const _ChartDayColumn({
    required this.point,
    required this.dateLabel,
    required this.fullDateLabel,
    required this.maxValue,
    required this.barColor,
    required this.selected,
    required this.onTap,
  });

  final OrganizerEventSalesPoint point;
  final String dateLabel;
  final String fullDateLabel;
  final int maxValue;
  final Color barColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final salesFactor = maxValue == 0
        ? 0.04
        : (point.tickets / maxValue).clamp(0.04, 1.0);
    final checkInFactor = maxValue == 0
        ? 0.04
        : (point.checkIns / maxValue).clamp(0.04, 1.0);

    return Tooltip(
      message:
          '$fullDateLabel\nTerjual: ${point.tickets} • Check-in: ${point.checkIns}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
          decoration: BoxDecoration(
            color: selected
                ? barColor.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              Text(
                '${point.tickets}',
                maxLines: 1,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeMicro,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: point.tickets > 0
                      ? AppTheme.offBlack
                      : AppTheme.slateGray,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Flexible(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: salesFactor,
                          widthFactor: 0.9,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            decoration: BoxDecoration(
                              color: point.tickets > 0
                                  ? barColor.withValues(
                                      alpha: selected ? 1.0 : 0.85,
                                    )
                                  : AppTheme.scrim.withValues(alpha: 0.08),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(5),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (point.checkIns > 0) ...<Widget>[
                      const SizedBox(width: 2),
                      Flexible(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: checkInFactor,
                            widthFactor: 0.9,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              decoration: BoxDecoration(
                                color: AppTheme.successColor.withValues(
                                  alpha: selected ? 1.0 : 0.85,
                                ),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(5),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTheme.fontSizeMicro,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? barColor : AppTheme.slateGray,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
