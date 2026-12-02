/// Banner poster event Organizer.
///
/// Meniru banner kartu pada halaman "Jelajahi Event" (lihat
/// `features/events/widgets/event_card.dart`) agar kartu event milik
/// penyelenggara memiliki tampilan yang sama: poster, chip kategori di kiri
/// atas, dan chip format pelaksanaan di kanan atas.
library;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../services/organizer_events/organizer_event_contract.dart';

class OrganizerEventPoster extends StatelessWidget {
  const OrganizerEventPoster({
    super.key,
    required this.posterUrl,
    required this.eventType,
    this.category,
    this.height = 140,
    this.title,
    this.center,
    this.scrim = false,
  });

  final String? posterUrl;
  final String eventType;
  final String? category;
  final double height;

  /// Nama acara yang ditampilkan di dalam banner (opsional).
  ///
  /// Bila diisi, banner menampilkan lapisan gradasi gelap agar nama acara dan
  /// ikon tiket tetap terbaca di atas poster apa pun. Kartu acara pada dashboard
  /// memakai mode ini; pemakaian lain (daftar event, detail, scanner) tidak
  /// berubah karena tetap membiarkan [title] kosong.
  final String? title;

  /// Ornamen di tengah banner (mis. ilustrasi tiket pada kartu dashboard).
  ///
  /// Bila diisi, widget ini menggantikan ikon tiket bawaan pada bagian tengah.
  /// Pemakaian lain tidak berubah karena default-nya `null`.
  final Widget? center;

  /// Gradasi gelap lembut pada banner (dipakai kartu dashboard) agar badge dan
  /// ilustrasi tiket tetap kontras di atas foto poster yang terang.
  ///
  /// Default `false` supaya banner pada halaman lain (Event Saya, detail)
  /// tampil seperti sebelumnya.
  final bool scrim;

  bool get _hasPoster => posterUrl != null && posterUrl!.trim().isNotEmpty;

  bool get _hasCategory => category != null && category!.trim().isNotEmpty;

  bool get _hasTitle => title != null && title!.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final badges = <Widget>[
      if (_hasCategory)
        // Kategori di kiri; `Expanded` mendorong badge mode acara ke kanan.
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(
                category!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppTheme.fontSizeCaption,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        )
      else
        const Spacer(),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          // Pill gelap translusen seperti referensi (bukan outline putih).
          color: AppTheme.offBlack.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(_formatIcon(eventType), size: 12, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              OrganizerEventFormat.label(eventType).toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: AppTheme.fontSizeCaption,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    ];

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Container(
              color: AppTheme.warmLightGray,
              child: _hasPoster
                  ? Image.network(
                      posterUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _buildFallback(),
                    )
                  : _buildFallback(),
            ),
          ),
          // Lapisan gradasi hanya saat banner memuat nama acara: memastikan teks
          // putih tetap terbaca di atas poster terang maupun gelap.
          if (_hasTitle)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      AppTheme.primaryColor.withValues(alpha: 0.05),
                      AppTheme.primaryDarkColor.withValues(alpha: 0.45),
                      AppTheme.offBlack.withValues(alpha: 0.86),
                    ],
                    stops: const <double>[0.1, 0.55, 1],
                  ),
                ),
              ),
            ),
          // Foto poster bisa sangat terang: lapisan gelap tipis menjaga badge
          // putih dan ilustrasi tiket tetap kontras. Gradasi identitas (fallback)
          // tidak diberi lapisan tambahan agar hitam→oranye tetap pekat.
          if (scrim && !_hasTitle && _hasPoster)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      AppTheme.offBlack.withValues(alpha: 0.34),
                      AppTheme.offBlack.withValues(alpha: 0.14),
                      AppTheme.offBlack.withValues(alpha: 0.46),
                    ],
                  ),
                ),
              ),
            ),
          if (scrim)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: height * 0.42,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      AppTheme.offBlack.withValues(alpha: 0),
                      AppTheme.offBlack.withValues(alpha: 0.22),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Row(children: badges),
          ),
          if (center != null)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Padding(
                    // Ruang atas menghindari tabrakan dengan baris badge.
                    padding: const EdgeInsets.only(top: 18),
                    child: center,
                  ),
                ),
              ),
            ),
          if (_hasTitle)
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: Row(
                children: <Widget>[
                  // Ikon tiket outline putih, sesuai referensi (tanpa kotak
                  // latar agar menyatu dengan foto header).
                  const Icon(
                    Icons.confirmation_number_outlined,
                    size: 30,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: AppTheme.fontSizeCardHeading,
                        fontWeight: FontWeight.w600,
                        height: 1.15,
                        letterSpacing: -0.2,
                        shadows: <Shadow>[
                          Shadow(
                            color: Color(0x80000000),
                            blurRadius: 8,
                            offset: Offset(0, 1),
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
    );
  }

  IconData _formatIcon(String type) {
    switch (type) {
      case OrganizerEventFormat.online:
        return Icons.videocam_outlined;
      case OrganizerEventFormat.hybrid:
        return Icons.cell_tower;
      default:
        return Icons.place_outlined;
    }
  }

  Widget _buildFallback() {
    return Container(
      key: const Key('organizer-event-poster-fallback'),
      decoration: BoxDecoration(gradient: AppTheme.brandGradient),
      child: Center(
        // Saat banner memuat nama acara atau ornamen tengah sendiri, ikon besar
        // di tengah tidak ditampilkan (hindari duplikasi dengan ikon tiket pada
        // baris judul).
        child: center != null || _hasTitle
            ? const SizedBox.shrink()
            : const Icon(
                Icons.confirmation_number_outlined,
                size: 48,
                color: Colors.white70,
              ),
      ),
    );
  }
}
