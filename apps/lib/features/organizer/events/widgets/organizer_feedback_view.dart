/// Komponen state UI bersama untuk layar Event Organizer.
///
/// Menyediakan loading, empty (dengan langkah berikutnya), error + retry, dan
/// akses ditolak tanpa membocorkan data event.
library;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/skeleton/skeleton.dart';

/// State memuat data Organizer.
///
/// Menampilkan label "sedang dimuat" yang ringkas di atas kerangka daftar
/// berkilau (skeleton + shimmer) — bukan spinner berputar. Bentuk kartu
/// mengikuti daftar event/peserta asli sehingga tinggi area tidak berubah saat
/// data muncul. Label tetap berupa teks nyata agar terbaca pembaca layar.
class OrganizerLoadingView extends StatelessWidget {
  const OrganizerLoadingView({
    super.key,
    this.message = 'Memuat data event...',
  });

  final String message;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.all(16),
    children: <Widget>[
      Text(
        message,
        style: TextStyle(
          fontSize: AppTheme.fontSizeLabel,
          color: AppTheme.slateGray,
        ),
      ),
      const SizedBox(height: 14),
      const SkeletonBlock(
        announce: false,
        child: Column(
          children: <Widget>[
            SkeletonListCard(margin: EdgeInsets.only(bottom: 12)),
            SkeletonListCard(margin: EdgeInsets.only(bottom: 12)),
            SkeletonListCard(margin: EdgeInsets.only(bottom: 12)),
            SkeletonListCard(margin: EdgeInsets.only(bottom: 12)),
            SkeletonListCard(margin: EdgeInsets.only(bottom: 12)),
          ],
        ),
      ),
    ],
  );
}

/// Empty state dengan aksi lanjutan yang jelas.
class OrganizerEmptyView extends StatelessWidget {
  const OrganizerEmptyView({
    super.key,
    required this.title,
    required this.description,
    this.icon = Icons.event_busy,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String description;
  final IconData icon;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 64, color: AppTheme.slateGray),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.slateGray),
          ),
          if (primaryLabel != null) ...<Widget>[
            const SizedBox(height: 20),
            FilledButton(onPressed: onPrimary, child: Text(primaryLabel!)),
          ],
          if (secondaryLabel != null) ...<Widget>[
            const SizedBox(height: 8),
            TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
          ],
        ],
      ),
    ),
  );
}

/// Error state aman: pesan + tombol coba lagi.
class OrganizerErrorView extends StatelessWidget {
  const OrganizerErrorView({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Gagal memuat data',
  });

  final String message;
  final String title;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.cloud_off, size: 64, color: AppTheme.errorColor),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.slateGray),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Akses ditolak tanpa detail event (tidak membocorkan judul/lokasi).
class OrganizerAccessDeniedView extends StatelessWidget {
  const OrganizerAccessDeniedView({
    super.key,
    this.onBack,
    this.message =
        'Event ini bukan milik akun Anda atau aksesnya sudah dicabut.',
  });

  final VoidCallback? onBack;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.lock_outline, size: 64, color: AppTheme.slateGray),
          const SizedBox(height: 16),
          Text(
            'Akses ditolak',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.slateGray),
          ),
          if (onBack != null) ...<Widget>[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back),
              label: const Text('Kembali ke Event Saya'),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Banner informasi netral (mis. penanda data simulasi).
class OrganizerInfoBanner extends StatelessWidget {
  const OrganizerInfoBanner({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.color,
    this.backgroundColor,
    this.borderColor,
    this.iconColor,
    this.textColor,
  });

  final String message;
  final IconData icon;
  final Color? color;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? iconColor;
  final Color? textColor;

  /// Aksen aktif: warna yang diminta pemanggil atau warna utama tema.
  Color get _accent => color ?? AppTheme.primaryColor;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: backgroundColor ?? _accent.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: borderColor ?? _accent.withValues(alpha: 0.35),
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: iconColor ?? _accent),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: textColor ?? _accent,
              fontSize: AppTheme.fontSizeLabel,
              height: 1.35,
            ),
          ),
        ),
      ],
    ),
  );
}
