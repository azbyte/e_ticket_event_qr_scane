/// Transisi halaman standar aplikasi.
///
/// Dipasang lewat `ThemeData.pageTransitionsTheme`, sehingga **semua**
/// `MaterialPageRoute` yang sudah ada (detail event, formulir, halaman admin,
/// dsb.) otomatis memakai animasi yang sama tanpa perlu mengubah satu per satu
/// pemanggilan `Navigator`. Route, parameter, dan hasil (return value) tetap
/// sama seperti sebelumnya.
library;

import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Slide ringan dari kanan + fade untuk perpindahan halaman bertingkat.
///
/// Halaman baru bergeser 6 % lebar layar (bukan 100 %) lalu memudar masuk,
/// sementara halaman lama bergeser sedikit ke kiri. Efeknya terasa seperti
/// Material 3 "fade forwards" namun lebih singkat (280 ms) dan lebih halus.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Duration get transitionDuration => AppMotion.pageForward;

  @override
  Duration get reverseTransitionDuration => AppMotion.pageReverse;

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enterAnimation = CurvedAnimation(
      parent: animation,
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    );
    final exitAnimation = CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppMotion.enter,
      reverseCurve: AppMotion.exit,
    );
    return SlideTransition(
      // Halaman lama tertutup: bergeser tipis ke kiri.
      position: Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-AppMotion.pageExitSlideOffset, 0),
      ).animate(exitAnimation),
      child: SlideTransition(
        // Halaman baru masuk dari kanan.
        position: Tween<Offset>(
          begin: const Offset(AppMotion.pageSlideOffset, 0),
          end: Offset.zero,
        ).animate(enterAnimation),
        child: FadeTransition(opacity: enterAnimation, child: child),
      ),
    );
  }
}

/// Route untuk perpindahan antar tab bottom navigation.
///
/// Tab tidak memakai slide dari kanan karena secara mental tab bukan halaman
/// bertingkat. Nama route dan guard di [AppRouter] tetap dipakai apa adanya
/// karena route ini hanya menggantikan *animasi*, bukan mekanisme navigasinya.
///
/// Route ini **tidak** menganimasikan seluruh halaman. Animasi level halaman
/// (fade + geser) membungkus `Scaffold` beserta `bottomNavigationBar`, sehingga
/// bidang hitam navigasi ikut bergeser dan memudar setiap kali tab berganti —
/// terlihat seperti bergetar. Karena itu transisi di sini nol, lalu animasi
/// masuk dipasang khusus pada isi halaman di dalam `OrganizerShell`
/// (`_TabContentTransition`, memakai [AppMotion.tabSwitch]): AppBar dan bottom
/// navigation tetap diam pada posisinya, hanya konten yang memudar masuk.
PageRoute<T> appTabRoute<T>({
  required RouteSettings settings,
  required WidgetBuilder builder,
}) {
  return PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
  );
}
