/// Mesin animasi *shimmer* untuk seluruh skeleton loading aplikasi.
///
/// Satu [AppShimmer] membungkus satu kelompok skeleton (biasanya satu blok
/// halaman) dan menggerakkan satu gradasi terang secara horizontal di atas
/// seluruh blok tersebut. Karena gradasi diterapkan lewat `ShaderMask` pada
/// satu subtree, semua blok di dalamnya berkilau seirama — bukan masing-masing
/// blok punya animasi sendiri. Konsekuensinya:
///
/// * **Hemat CPU/GPU** — hanya satu `AnimationController` dan satu `ShaderMask`
///   per kelompok, bukan satu ticker per baris skeleton.
/// * **Ringan saat berpindah halaman** — `TickerProviderStateMixin` otomatis
///   mematikan ticker ketika subtree tidak terlihat (`TickerMode`).
///
/// Animasi dihentikan (skeleton tetap tampil statis) ketika pengguna meminta
/// *reduced motion* lewat `MediaQuery.disableAnimations` atau
/// `MediaQuery.accessibleNavigation`, sesuai preferensi aksesibilitas sistem.
library;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Durasi satu putaran sapuan shimmer.
///
/// 1,5 detik terasa tenang: cukup untuk menandakan "sedang memuat" tanpa
/// menarik perhatian berulang seperti spinner cepat.
const Duration _appShimmerPeriod = Duration(milliseconds: 1500);

/// Pembungkus animasi shimmer untuk kelompok skeleton.
class AppShimmer extends StatefulWidget {
  const AppShimmer({super.key, required this.child, this.enabled = true});

  /// Subtree yang seluruh bloknya akan diberi efek kilau.
  final Widget child;

  /// `false` menampilkan skeleton tanpa animasi (mis. saat pengujian).
  final bool enabled;

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _appShimmerPeriod,
  );

  bool _reduceMotion = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Dibaca ulang di sini (bukan di build) agar tidak memicu setState saat
    // frame berjalan; nilainya hanya berubah bila preferensi sistem berubah.
    _reduceMotion = _readReduceMotion(context);
    _syncTicker();
  }

  @override
  void didUpdateWidget(AppShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// True bila pengguna meminta animasi dikurangi.
  ///
  /// `maybe...Of` dipakai agar widget tetap aman dipakai di luar `MediaQuery`
  /// (mis. pada pengujian widget yang hanya membungkus sebagian tree).
  static bool _readReduceMotion(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final accessibleNavigation =
        MediaQuery.maybeAccessibleNavigationOf(context) ?? false;
    return disableAnimations || accessibleNavigation;
  }

  void _syncTicker() {
    final shouldAnimate = widget.enabled && !_reduceMotion;
    if (shouldAnimate) {
      if (!_started) {
        _started = true;
        _controller.repeat();
      } else if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || _reduceMotion) return widget.child;

    return AnimatedBuilder(
      animation: _controller,
      // `child` diteruskan agar subtree skeleton tidak ikut dibangun ulang
      // setiap frame; hanya shader-nya yang dihitung ulang.
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (Rect bounds) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          // Sapuan dibuat **transparan di kedua ujung** dan hanya pekat di
          // tengah pita. Dengan `BlendMode.srcATop` hasilnya: area di luar pita
          // tetap memakai warna aslinya (permukaan kartu, border, teks), dan
          // hanya pita terang yang mengangkat warna placeholder. Ini mencegah
          // permukaan kartu ikut berubah menjadi abu-abu skeleton.
          colors: <Color>[
            const Color(0x00FFFFFF),
            const Color(0x00FFFFFF),
            AppTheme.skeletonHighlight,
            const Color(0x00FFFFFF),
            const Color(0x00FFFFFF),
          ],
          // Pita terang selebar ~30% agar sapuan terlihat lembut, bukan garis
          // tajam. Nilai stop dipilih simetris supaya kilau tidak "berhenti".
          stops: const <double>[0, 0.35, 0.5, 0.65, 1],
          transform: _SlidingGradientTransform(-0.75 + 1.5 * _controller.value),
        ).createShader(bounds),
        child: child,
      ),
    );
  }
}

/// Menggeser gradasi secara horizontal sebesar fraksi lebar bounds.
///
/// Rentang -0.75 → +0.75 dipakai agar pita terang selalu berada di dalam
/// (atau tepat di tepi) area skeleton, sehingga tidak ada jeda "kosong" yang
/// membuat animasi terlihat berkedip.
class _SlidingGradientTransform extends GradientTransform {
  const _SlidingGradientTransform(this.slidePercent);

  final double slidePercent;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * slidePercent, 0, 0);
}
