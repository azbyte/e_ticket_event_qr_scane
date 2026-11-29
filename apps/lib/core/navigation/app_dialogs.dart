/// Helper dialog aplikasi dengan animasi fade + scale ringan.
///
/// `showDialog` bawaan Flutter hanya memudarkan dialog (150 ms) tanpa efek
/// skala. Helper ini menjaga **API yang sama** dengan `showDialog` sehingga
/// dapat dipakai sebagai pengganti langsung tanpa mengubah isi, fungsi, maupun
/// validasi dialog. Skala yang dipakai kecil (0.96 → 1.0) agar tidak terasa
/// seperti zoom.
library;

import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Menampilkan dialog dengan transisi fade + scale ringan.
///
/// Signature sengaja dibuat identik dengan [showDialog] agar seluruh pemanggil
/// yang ada dapat memakai helper ini tanpa perubahan lain.
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useRootNavigator = true,
  bool useSafeArea = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
}) {
  final NavigatorState navigator = useRootNavigator
      ? Navigator.of(context, rootNavigator: true)
      : Navigator.of(context);
  final CapturedThemes themes = InheritedTheme.capture(
    from: context,
    to: navigator.context,
  );
  return navigator.push<T>(
    _AppDialogRoute<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor,
      barrierLabel: barrierLabel,
      useSafeArea: useSafeArea,
      settings: routeSettings,
      themes: themes,
      anchorPoint: anchorPoint,
      traversalEdgeBehavior: traversalEdgeBehavior,
    ),
  );
}

/// [DialogRoute] dengan durasi dan transisi aplikasi.
///
/// Mewarisi seluruh perilaku `DialogRoute` (barrier, safe area, penangkapan
/// tema, tombol kembali) sehingga dialog tetap dapat ditutup dan diisi seperti
/// sebelumnya.
class _AppDialogRoute<T> extends DialogRoute<T> {
  _AppDialogRoute({
    required super.context,
    required super.builder,
    super.barrierDismissible,
    super.barrierColor,
    super.barrierLabel,
    super.useSafeArea,
    super.settings,
    super.themes,
    super.anchorPoint,
    super.traversalEdgeBehavior,
  });

  @override
  Duration get transitionDuration => AppMotion.dialog;

  @override
  Duration get reverseTransitionDuration => AppMotion.dialog;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
        child: child,
      ),
    );
  }
}
