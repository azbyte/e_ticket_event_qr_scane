/// Kontrol pergantian tema (Terang / Sistem / Gelap).
///
/// Berbentuk pill dengan ikon matahari dan bulan (ditambah opsi mengikuti
/// sistem) sehingga pengguna dapat melihat tema aktif sekilas. Perubahan
/// berlaku seketika karena [ThemeProvider] langsung mengganti palet aktif.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../theme/theme_provider.dart';

class ThemeModeToggle extends StatelessWidget {
  const ThemeModeToggle({super.key, this.showSystemOption = true});

  /// Menampilkan opsi "Sistem". Bila `false` hanya Terang dan Gelap.
  final bool showSystemOption;

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, theme, _) {
        final ThemeMode mode = theme.mode;
        return Semantics(
          container: true,
          label: 'Pilihan tema tampilan aplikasi',
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.subtleGray),
            ),
            child: Row(
              children: <Widget>[
                _ThemeSegment(
                  key: const Key('theme-toggle-light'),
                  icon: Icons.wb_sunny_outlined,
                  activeIcon: Icons.wb_sunny,
                  label: 'Terang',
                  selected: mode == ThemeMode.light,
                  onTap: () => theme.setMode(ThemeMode.light),
                ),
                if (showSystemOption)
                  _ThemeSegment(
                    key: const Key('theme-toggle-system'),
                    icon: Icons.brightness_auto_outlined,
                    activeIcon: Icons.brightness_auto,
                    label: 'Sistem',
                    selected: mode == ThemeMode.system,
                    onTap: () => theme.setMode(ThemeMode.system),
                  ),
                _ThemeSegment(
                  key: const Key('theme-toggle-dark'),
                  icon: Icons.dark_mode_outlined,
                  activeIcon: Icons.dark_mode,
                  label: 'Gelap',
                  selected: mode == ThemeMode.dark,
                  onTap: () => theme.setMode(ThemeMode.dark),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Tombol ikon ringkas untuk AppBar halaman yang tidak memiliki tab Profil
/// (mis. Dashboard Staf). Menampilkan mode aktif dengan ikon matahari/bulan.
class ThemeModeIconButton extends StatelessWidget {
  const ThemeModeIconButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, theme, _) {
        return PopupMenuButton<ThemeMode>(
          key: const Key('theme-mode-menu'),
          tooltip: 'Tema tampilan',
          icon: Icon(
            theme.isDark ? Icons.dark_mode : Icons.wb_sunny_outlined,
            color: AppTheme.offBlack,
          ),
          onSelected: theme.setMode,
          itemBuilder: (context) => <PopupMenuEntry<ThemeMode>>[
            _menuItem(
              theme: theme,
              mode: ThemeMode.light,
              icon: Icons.wb_sunny_outlined,
              label: 'Mode Terang',
            ),
            _menuItem(
              theme: theme,
              mode: ThemeMode.system,
              icon: Icons.brightness_auto_outlined,
              label: 'Ikuti Sistem',
            ),
            _menuItem(
              theme: theme,
              mode: ThemeMode.dark,
              icon: Icons.dark_mode_outlined,
              label: 'Mode Gelap',
            ),
          ],
        );
      },
    );
  }

  PopupMenuItem<ThemeMode> _menuItem({
    required ThemeProvider theme,
    required ThemeMode mode,
    required IconData icon,
    required String label,
  }) {
    final bool selected = theme.mode == mode;
    return PopupMenuItem<ThemeMode>(
      value: mode,
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: selected ? AppTheme.primaryColor : null),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppTheme.fontSizeBody,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? AppTheme.primaryColor : AppTheme.offBlack,
              ),
            ),
          ),
          if (selected)
            Icon(Icons.check, size: 18, color: AppTheme.primaryColor),
        ],
      ),
    );
  }
}

class _ThemeSegment extends StatelessWidget {
  const _ThemeSegment({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color foreground = selected ? AppTheme.primaryColor : AppTheme.slateGray;
    return Expanded(
      child: Tooltip(
        message: 'Tema $label',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 40,
            decoration: BoxDecoration(
              color: selected ? AppTheme.pureWhite : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? AppTheme.subtleGray : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(selected ? activeIcon : icon, size: 16, color: foreground),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: foreground,
                      fontSize: AppTheme.fontSizeCaption,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
