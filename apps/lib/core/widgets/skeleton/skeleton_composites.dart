/// Kumpulan skeleton komposit yang meniru bentuk komponen asli aplikasi.
///
/// Setiap komposit memakai dimensi, padding, radius, dan susunan yang sama
/// dengan widget aslinya (lihat dokumentasi tiap kelas), sehingga pergantian
/// skeleton → konten nyata tidak menggeser tata letak. Komposit ini dipakai
/// ulang oleh banyak layar; skeleton yang benar-benar khas satu halaman
/// disusun dari primitif di `skeleton_box.dart` pada layar tersebut.
library;

import 'package:flutter/material.dart';

import 'skeleton_box.dart';

/// Baris informasi ikon + teks (tanggal, lokasi, jumlah).
class SkeletonInfoRow extends StatelessWidget {
  const SkeletonInfoRow({super.key, this.textWidth = 140, this.iconSize = 15});

  final double textWidth;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      SkeletonBox(width: iconSize, height: iconSize, radius: 4),
      const SizedBox(width: 6),
      SkeletonLine(width: textWidth, height: 11),
    ],
  );
}

/// Judul bagian beserta aksi di kanan (mis. "Event Pilihan" + "Lihat Semua").
class SkeletonSectionHeader extends StatelessWidget {
  const SkeletonSectionHeader({
    super.key,
    this.titleWidth = 150,
    this.showAction = true,
  });

  final double titleWidth;
  final bool showAction;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: <Widget>[
      SkeletonLine(width: titleWidth, height: 18),
      if (showAction) const SkeletonLine(width: 72, height: 14),
    ],
  );
}

/// Satu baris bergaya `ListTile`: avatar/ikon, dua baris teks, dan trailing.
class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({
    super.key,
    this.showAvatar = true,
    this.showSubtitle = true,
    this.showTrailing = true,
    this.avatarSize = SkeletonSizes.avatarSize,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  });

  final bool showAvatar;
  final bool showSubtitle;
  final bool showTrailing;
  final double avatarSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        if (showAvatar) ...<Widget>[
          SkeletonCircle(diameter: avatarSize),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SkeletonLine(height: 14, widthFactor: 0.62),
              if (showSubtitle) ...<Widget>[
                const SizedBox(height: 8),
                const SkeletonLine(height: 11, widthFactor: 0.9),
              ],
            ],
          ),
        ),
        if (showTrailing) ...<Widget>[
          const SizedBox(width: 12),
          const SkeletonPill(width: 56, height: 20),
        ],
      ],
    ),
  );
}

/// Kerangka kartu daftar berisi [SkeletonListTile] di dalam kartu ber-border.
class SkeletonListCard extends StatelessWidget {
  const SkeletonListCard({
    super.key,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    this.showAvatar = true,
    this.showTrailing = true,
  });

  final EdgeInsetsGeometry margin;
  final bool showAvatar;
  final bool showTrailing;

  @override
  Widget build(BuildContext context) => SkeletonCard(
    margin: margin,
    padding: EdgeInsets.zero,
    child: SkeletonListTile(showAvatar: showAvatar, showTrailing: showTrailing),
  );
}

/// Kerangka kartu event — mengikuti `EventCard`: banner 140, padding 16,
/// judul dua baris, baris tanggal/lokasi, dan footer status.
class SkeletonEventCard extends StatelessWidget {
  const SkeletonEventCard({
    super.key,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    this.bannerHeight = 140,
  });

  final EdgeInsetsGeometry margin;
  final double bannerHeight;

  @override
  Widget build(BuildContext context) => SkeletonCard(
    margin: margin,
    padding: EdgeInsets.zero,
    radius: SkeletonSizes.featureCardRadius,
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SkeletonBox(height: bannerHeight, width: double.infinity, radius: 0),
        const Padding(
          padding: EdgeInsets.all(SkeletonSizes.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SkeletonLine(
                height: SkeletonSizes.titleHeight,
                widthFactor: 0.88,
              ),
              SizedBox(height: 8),
              SkeletonLine(
                height: SkeletonSizes.titleHeight,
                widthFactor: 0.52,
              ),
              SizedBox(height: 12),
              SkeletonInfoRow(textWidth: 132),
              SizedBox(height: 8),
              SkeletonInfoRow(textWidth: 104),
              SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  SkeletonPill(width: 66, height: 18),
                  SkeletonPill(width: 92, height: 18),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Kerangka kartu pesanan — mengikuti kartu `order_list_screen`: kode pesanan
/// + badge status, divider, judul event, baris waktu/jumlah, lalu total harga.
class SkeletonOrderCard extends StatelessWidget {
  const SkeletonOrderCard({
    super.key,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => SkeletonCard(
    margin: margin,
    padding: const EdgeInsets.all(SkeletonSizes.cardPadding),
    radius: SkeletonSizes.featureCardRadius,
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            SkeletonLine(width: 92, height: 12),
            SkeletonPill(width: 78, height: 22),
          ],
        ),
        SizedBox(height: 16),
        Divider(height: 1),
        SizedBox(height: 16),
        SkeletonLine(height: SkeletonSizes.titleHeight, widthFactor: 0.78),
        SizedBox(height: 10),
        Row(
          children: <Widget>[
            SkeletonBox(width: 14, height: 14, radius: 4),
            SizedBox(width: 4),
            SkeletonLine(width: 110, height: 11),
            Spacer(),
            SkeletonLine(width: 54, height: 11),
          ],
        ),
        SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            SkeletonLine(width: 64, height: 11),
            SkeletonLine(width: 88, height: 16),
          ],
        ),
      ],
    ),
  );
}

/// Kerangka kartu e-ticket — mengikuti kartu `ticket_list_screen`: bilah aksen
/// 6 px di atas, lalu judul, kode tiket, dan status.
class SkeletonTicketCard extends StatelessWidget {
  const SkeletonTicketCard({
    super.key,
    this.margin = const EdgeInsets.only(bottom: 14),
  });

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => SkeletonCard(
    margin: margin,
    padding: EdgeInsets.zero,
    radius: SkeletonSizes.featureCardRadius,
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SkeletonBox(height: 6, width: double.infinity, radius: 0),
        const Padding(
          padding: EdgeInsets.all(SkeletonSizes.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SkeletonLine(
                          height: SkeletonSizes.titleHeight,
                          widthFactor: 0.7,
                        ),
                        SizedBox(height: 10),
                        SkeletonLine(width: 128, height: 11),
                      ],
                    ),
                  ),
                  SizedBox(width: 12),
                  SkeletonPill(width: 68, height: 22),
                ],
              ),
              SizedBox(height: 16),
              SkeletonInfoRow(textWidth: 118),
              SizedBox(height: 8),
              SkeletonInfoRow(textWidth: 96),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Kerangka kartu notifikasi — mengikuti item `notification_list_screen`:
/// avatar ikon, judul, dua baris pesan, dan waktu.
class SkeletonNotificationTile extends StatelessWidget {
  const SkeletonNotificationTile({
    super.key,
    this.margin = const EdgeInsets.only(bottom: 10),
  });

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => SkeletonCard(
    margin: margin,
    padding: const EdgeInsets.all(SkeletonSizes.cardPadding),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SkeletonCircle(diameter: 40),
        SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SkeletonLine(height: 14, widthFactor: 0.58),
              SizedBox(height: 8),
              SkeletonLine(height: 11),
              SizedBox(height: 6),
              SkeletonLine(height: 11, widthFactor: 0.72),
              SizedBox(height: 8),
              SkeletonLine(width: 64, height: 9),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Kerangka satu kotak statistik — mengikuti `AdminStatTile`: padding 14,
/// blok ikon 34, nilai besar, lalu label.
class SkeletonStatCard extends StatelessWidget {
  const SkeletonStatCard({super.key, this.valueWidth = 56});

  final double valueWidth;

  @override
  Widget build(BuildContext context) => SkeletonCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const SkeletonBox(width: 34, height: 34, radius: 10),
        const SizedBox(height: 10),
        SkeletonLine(width: valueWidth, height: 18),
        const SizedBox(height: 6),
        const SkeletonLine(width: 72, height: 11),
      ],
    ),
  );
}

/// Grid statistik skeleton dengan aturan kolom yang sama seperti
/// `AdminStatGrid` (2 kolom, 4 kolom pada layar lebar) agar dashboard tidak
/// melompat saat angka asli muncul.
class SkeletonStatGrid extends StatelessWidget {
  const SkeletonStatGrid({
    super.key,
    this.tileCount = 4,
    this.fourColumnMinWidth = 720,
    this.spacing = 12,
    this.tileHeight,
  });

  final int tileCount;
  final double fourColumnMinWidth;
  final double spacing;
  final double? tileHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= fourColumnMinWidth ? 4 : 2;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: <Widget>[
            for (var index = 0; index < tileCount; index++)
              SizedBox(
                width: width,
                height: tileHeight,
                child: const SkeletonStatCard(),
              ),
          ],
        );
      },
    );
  }
}

/// Kerangka kartu grafik: judul, keterangan, lalu batang-batang placeholder
/// dengan tinggi bervariasi agar siluetnya menyerupai grafik asli.
class SkeletonChartCard extends StatelessWidget {
  const SkeletonChartCard({
    super.key,
    this.chartHeight = 150,
    this.barFactors = const <double>[0.45, 0.72, 0.58, 0.9, 0.64, 0.8, 0.5],
    this.showLegend = true,
  });

  final double chartHeight;
  final List<double> barFactors;
  final bool showLegend;

  @override
  Widget build(BuildContext context) => SkeletonCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const SkeletonLine(width: 132, height: 16),
            const Spacer(),
            if (showLegend) const SkeletonPill(width: 64, height: 20),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: chartHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (
                var index = 0;
                index < barFactors.length;
                index++
              ) ...<Widget>[
                if (index > 0) const SizedBox(width: 10),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.bottomCenter,
                    heightFactor: barFactors[index],
                    child: SkeletonBox(
                      width: double.infinity,
                      height: double.infinity,
                      radius: 6,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

/// Satu baris tabel skeleton (data admin/daftar peserta).
class SkeletonTableRow extends StatelessWidget {
  const SkeletonTableRow({
    super.key,
    this.columns = const <double>[0.5, 0.3, 0.2],
  });

  /// Fraksi lebar tiap kolom (jumlahnya sebaiknya 1).
  final List<double> columns;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: <Widget>[
        for (var index = 0; index < columns.length; index++) ...<Widget>[
          if (index > 0) const SizedBox(width: 12),
          Expanded(
            flex: (columns[index] * 100).round(),
            child: const SkeletonLine(height: 12),
          ),
        ],
      ],
    ),
  );
}

/// Kerangka satu isian formulir: label kecil di atas kotak input 48 dp.
class SkeletonField extends StatelessWidget {
  const SkeletonField({super.key, this.labelWidth = 96, this.height = 48});

  final double labelWidth;
  final double height;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      SkeletonLine(width: labelWidth, height: 11),
      const SizedBox(height: 8),
      SkeletonBox(height: height, width: double.infinity, radius: 12),
    ],
  );
}
