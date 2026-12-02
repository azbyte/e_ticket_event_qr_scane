/// Komponen visual bersama halaman Admin.
///
/// Satu sumber definisi untuk permukaan kartu, judul halaman/seksi, kotak
/// statistik, chip status, kolom pencarian, kontrol filter, dan state
/// loading/empty/error. Tujuannya menyamakan warna, radius, jarak, tipografi,
/// dan perilaku responsif halaman Admin dengan halaman Organizer.
///
/// Komponen di sini hanya mengatur tampilan: seluruh data, validasi, callback,
/// dan perilaku (onChanged/onSubmitted/onRetry) diteruskan apa adanya dari
/// pemanggil.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import 'admin_surface.dart';

/// Permukaan kartu standar halaman Admin (putih, radius 16, shadow lembut).
class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Bila diisi, seluruh permukaan kartu menjadi area sentuh.
  final VoidCallback? onTap;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(
      radius ?? AdminSurface.cardRadius,
    );
    final content = Padding(padding: padding, child: child);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: AdminSurface.cardDecoration(borderRadius: borderRadius),
      child: Material(
        color: Colors.transparent,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}

/// Judul halaman di dalam konten.
///
/// Dipakai halaman utama Admin karena AppBar menampilkan wordmark aplikasi;
/// hierarki halaman tetap terbaca dari judul + deskripsi singkat ini.
class AdminPageHeader extends StatelessWidget {
  const AdminPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.showTitle = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (showTitle)
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTheme.fontSizeSectionHeading,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              height: 1.2,
              color: AppTheme.offBlack,
            ),
          ),
        if (subtitle != null) ...<Widget>[
          if (showTitle) const SizedBox(height: 4),
          Text(
            subtitle!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              height: 1.35,
              color: AppTheme.slateGray,
            ),
          ),
        ],
      ],
    );

    if (trailing == null) return heading;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: heading),
        const SizedBox(width: 12),
        trailing!,
      ],
    );
  }
}

/// Judul seksi di dalam halaman Admin.
class AdminSectionHeader extends StatelessWidget {
  const AdminSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppTheme.fontSizeBodyLarge,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            height: 1.25,
            color: AppTheme.offBlack,
          ),
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              height: 1.35,
              color: AppTheme.slateGray,
            ),
          ),
        ],
      ],
    );

    if (trailing == null) return heading;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(child: heading),
        const SizedBox(width: 12),
        trailing!,
      ],
    );
  }
}

/// Satu kotak statistik Admin.
///
/// Lebar mengikuti grid induk ([AdminStatGrid]) sehingga label panjang tidak
/// memaksa tinggi tetap dan tidak menimbulkan overflow.
class AdminStatTile extends StatelessWidget {
  static const double _tilePadding = 14;
  static const double _iconSize = 34;

  const AdminStatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.color,
    this.isLoading = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final Color accent = color ?? AppTheme.primaryColor;
    return Container(
      padding: const EdgeInsets.all(_tilePadding),
      decoration: AdminSurface.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            height: _iconSize,
            width: double.infinity,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[
                Container(
                  width: _iconSize,
                  height: _iconSize,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: accent),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-_tilePadding, 0),
                child: SizedBox(
                  width: _iconSize + _tilePadding * 2,
                  child: Center(
                    // Saat data statistik masih dimuat, angka diganti blok
                    // skeleton berkilau dengan tinggi yang sama seperti nilai
                    // asli (`titleLarge`), bukan spinner kecil di sudut kartu.
                    child: isLoading
                        ? const AppShimmer(
                            child: SkeletonLine(width: 44, height: 22),
                          )
                        : FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              value,
                              maxLines: 1,
                              softWrap: false,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    color: AppTheme.offBlack,
                                  ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppTheme.fontSizeCaption,
              height: 1.3,
              color: AppTheme.slateGray,
            ),
          ),
        ],
      ),
    );
  }
}

/// Grid statistik responsif: 2 kolom pada layar sempit, 4 kolom pada layar lebar.
class AdminStatGrid extends StatelessWidget {
  const AdminStatGrid({
    super.key,
    required this.tiles,
    this.fourColumnMinWidth = 720,
    this.spacing = 12,
    this.tileHeight,
  });

  final List<Widget> tiles;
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
            for (final tile in tiles)
              SizedBox(width: width, height: tileHeight, child: tile),
          ],
        );
      },
    );
  }
}

/// Nada warna chip status/badge Admin (semua memakai latar lembut tema).
enum AdminTone { brand, success, warning, danger, neutral }

/// Chip status/badge ringkas dengan latar lembut.
class AdminStatusChip extends StatelessWidget {
  const AdminStatusChip({
    super.key,
    required this.label,
    this.tone = AdminTone.neutral,
    this.dense = false,
  });

  final String label;
  final AdminTone tone;

  /// Versi kecil untuk badge peran/label pendek di dalam baris teks.
  final bool dense;

  static (Color, Color) colorsFor(AdminTone tone) => switch (tone) {
    AdminTone.brand => (AppTheme.softTerracottaBg, AppTheme.primaryColor),
    AdminTone.success => (AppTheme.softGreenBg, AppTheme.successColor),
    AdminTone.warning => (AppTheme.softAmberBg, AppTheme.warningColor),
    AdminTone.danger => (AppTheme.softRedBg, AppTheme.errorColor),
    AdminTone.neutral => (AppTheme.warmLightGray, AppTheme.slateGray),
  };

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = colorsFor(tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(dense ? 12 : 20),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: dense ? 10 : 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: dense ? 0.2 : 0,
          color: foreground,
        ),
      ),
    );
  }
}

/// Kolom pencarian standar halaman Admin.
///
/// Tampilan mengikuti input aplikasi (permukaan putih, radius 12, border tipis)
/// dan ikon hapus muncul otomatis saat kolom berisi teks. Callback diteruskan
/// apa adanya; [onClear] dipakai halaman yang perlu memuat ulang data.
class AdminSearchField extends StatelessWidget {
  const AdminSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        key: fieldKey,
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: TextStyle(
          fontSize: AppTheme.fontSizeBody,
          color: AppTheme.offBlack,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          isDense: true,
          prefixIcon: const Icon(Icons.search, size: 20),
          prefixIconConstraints: const BoxConstraints(
            minWidth: 40,
            minHeight: 40,
          ),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  icon: const Icon(Icons.close, size: 18),
                  style: IconButton.styleFrom(
                    foregroundColor: AppTheme.slateGray,
                    minimumSize: const Size(36, 36),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                    onClear?.call();
                  },
                ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
        ),
      ),
    );
  }
}

/// Chip filter pilihan tunggal dengan gaya yang sama di seluruh halaman Admin.
class AdminFilterChip extends StatelessWidget {
  const AdminFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: AppTheme.fontSizeLabel,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? AppTheme.primaryColor : AppTheme.offBlack,
      ),
      backgroundColor: AppTheme.pureWhite,
      selectedColor: AppTheme.softPeachBg,
      side: BorderSide(
        color: selected
            ? AppTheme.primaryColor.withValues(alpha: 0.35)
            : AppTheme.subtleGray,
      ),
      shape: const StadiumBorder(),
    );
  }
}

/// Deretan chip filter yang dapat digulir horizontal (aman di layar sempit).
class AdminFilterChipBar extends StatelessWidget {
  const AdminFilterChipBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          for (var index = 0; index < children.length; index++) ...<Widget>[
            if (index > 0) const SizedBox(width: 8),
            children[index],
          ],
        ],
      ),
    );
  }
}

/// Dropdown filter dengan bingkai permukaan putih agar sejajar kolom pencarian.
class AdminDropdownField<T> extends StatelessWidget {
  const AdminDropdownField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.subtleGray),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          style: TextStyle(
            fontSize: AppTheme.fontSizeLabel,
            fontWeight: FontWeight.w600,
            color: AppTheme.offBlack,
          ),
          icon: Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: AppTheme.slateGray,
          ),
        ),
      ),
    );
  }
}

/// State memuat data.
///
/// Menampilkan label "sedang dimuat" yang ringkas di atas kerangka daftar
/// (skeleton + shimmer) yang menyerupai baris data Admin — bukan spinner
/// berputar. [message] tetap berupa teks nyata agar terbaca pembaca layar.
class AdminLoadingView extends StatelessWidget {
  const AdminLoadingView({super.key, this.message = 'Memuat data...'});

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

/// State kosong dengan aksi lanjutan opsional.
class AdminEmptyView extends StatelessWidget {
  const AdminEmptyView({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.softTerracottaBg,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: AppTheme.primaryColor),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppTheme.fontSizeBodyLarge,
              fontWeight: FontWeight.w600,
              color: AppTheme.offBlack,
            ),
          ),
          if (message != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppTheme.fontSizeLabel,
                height: 1.4,
                color: AppTheme.slateGray,
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: 18),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}

/// State gagal memuat data: pesan + tombol coba lagi.
class AdminErrorView extends StatelessWidget {
  const AdminErrorView({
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
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.softRedBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.cloud_off,
              size: 28,
              color: AppTheme.errorColor,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppTheme.fontSizeBodyLarge,
              fontWeight: FontWeight.w600,
              color: AppTheme.offBlack,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppTheme.fontSizeLabel,
              height: 1.4,
              color: AppTheme.slateGray,
            ),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Banner informasi ringkas (mis. status pemuatan atau kegagalan data).
///
/// Tetap memakai warna tema dengan latar lembut sehingga tidak muncul sebagai
/// warna liar di tengah halaman; aksi opsional ditempatkan di kanan.
class AdminInfoBanner extends StatelessWidget {
  const AdminInfoBanner({
    super.key,
    required this.message,
    this.tone = AdminTone.neutral,
    this.icon = Icons.info_outline,
    this.actionLabel,
    this.onAction,
    this.showProgress = false,
  });

  final String message;
  final AdminTone tone;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = AdminStatusChip.colorsFor(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: <Widget>[
          if (showProgress)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: foreground,
              ),
            )
          else
            Icon(icon, size: 17, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: AppTheme.fontSizeLabel,
                height: 1.35,
                color: foreground,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: foreground,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
