/// Helper dialog dan modal sheet aplikasi dengan efek pemisahan latar.
///
/// Menambahkan overlay gelap kontras, blur halus pada latar yang ditimpa,
/// serta transisi fade + scale ringan (0.96 -> 1.0) agar pop-up terlihat jelas
/// terpisah dari halaman di bawahnya.
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_motion.dart';

/// Warna barrier standar untuk seluruh pop-up agar konten di belakang meredup.
///
/// Mengikuti token tema supaya lapisan peredup tetap terbaca di kedua mode.
Color get appPopupBarrierColor => AppTheme.shadowBase.withValues(alpha: 0.65);

/// Menampilkan dialog dengan barrier kontras, blur latar, dan fade + scale ringan.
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
      barrierColor: barrierColor ?? appPopupBarrierColor,
      barrierLabel: barrierLabel,
      useSafeArea: useSafeArea,
      settings: routeSettings,
      themes: themes,
      anchorPoint: anchorPoint,
      traversalEdgeBehavior: traversalEdgeBehavior,
    ),
  );
}

/// Menampilkan modal bottom sheet dengan barrier kontras + blur latar.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
}) {
  final NavigatorState navigator = Navigator.of(
    context,
    rootNavigator: useRootNavigator,
  );
  final MaterialLocalizations localizations = MaterialLocalizations.of(context);
  return navigator.push<T>(
    _AppBottomSheetRoute<T>(
      builder: builder,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: isScrollControlled,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      backgroundColor: backgroundColor,
      elevation: elevation,
      shape: shape,
      clipBehavior: clipBehavior,
      constraints: constraints,
      isDismissible: isDismissible,
      modalBarrierColor: barrierColor ?? appPopupBarrierColor,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle ?? true,
      settings: routeSettings,
      useSafeArea: useSafeArea,
      anchorPoint: anchorPoint,
    ),
  );
}

/// [DialogRoute] dengan durasi, blur latar, dan transisi aplikasi.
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
  ImageFilter? get filter => ImageFilter.blur(sigmaX: 4, sigmaY: 4);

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

/// [ModalBottomSheetRoute] dengan blur latar agar bottom sheet lebih menonjol.
class _AppBottomSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _AppBottomSheetRoute({
    required super.builder,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.backgroundColor,
    super.elevation,
    super.shape,
    super.clipBehavior,
    super.constraints,
    super.modalBarrierColor,
    super.isDismissible,
    super.enableDrag,
    super.showDragHandle,
    required super.isScrollControlled,
    super.settings,
    super.useSafeArea,
    super.anchorPoint,
  });

  @override
  ImageFilter? get filter => ImageFilter.blur(sigmaX: 4, sigmaY: 4);
}
