import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_wordmark.dart';
import '../../../core/widgets/skeleton/skeleton.dart';
import 'auth_skeleton.dart';
import 'auth_visuals.dart';

/// Kerangka bersama halaman autentikasi (Login, Register, Lupa Password).
///
/// Halaman memakai konsep *full-screen*: tidak ada kartu yang mengambang di
/// tengah layar. Header bergradasi hitam→oranye menutup penuh tepi atas layar
/// (termasuk area status bar), lalu bertransisi ke area formulir putih melalui
/// bentuk gelombang. Area formulir mengisi seluruh sisa layar, lebarnya
/// dibatasi pada layar besar, dan selalu dapat di-scroll sehingga field tidak
/// tertutup keyboard.
///
/// Seluruh ukuran (tinggi header, ilustrasi, tipografi, jarak, lebar kolom)
/// dihitung dari viewport oleh [AuthVisuals.layoutFor] — tidak dipatok untuk
/// satu ukuran HP saja.
///
/// **Satu pohon widget untuk dua state.** Konstruktor [AuthShell.skeleton]
/// memakai `LayoutBuilder`, `AuthVisuals.layoutFor`, `_AuthHeader`,
/// `_AuthFormArea`, dan `_AuthFormBody` yang *sama persis* dengan halaman asli;
/// yang diganti hanya isi visualnya (teks → blok placeholder, ilustrasi → blok
/// placeholder). Karena metrik, padding, jarak antar elemen, dan perilaku
/// scroll berasal dari kode yang sama, posisi dan ukuran setiap komponen tidak
/// bergeser saat skeleton berganti menjadi halaman login sebenarnya.
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.headerSubtitle,
    required this.title,
    this.description,
    required this.form,
    required this.footer,
  }) : _skeleton = false;

  /// Varian skeleton dari halaman yang sama.
  ///
  /// [headerSubtitle], [title], dan [description] di sini **tidak dirender**;
  /// nilainya hanya dipakai untuk mengukur jumlah baris dan lebar tiap baris
  /// teks nyata (`TextPainter` dengan gaya font yang sama) sehingga blok
  /// placeholder menempati kotak yang identik dengan teks aslinya.
  const AuthShell.skeleton({
    super.key,
    this.headerSubtitle =
        'Kelola event, terbitkan tiket, dan atur peserta dalam satu platform.',
    this.title = 'Selamat Datang',
    this.description =
        'Masuk sebagai Penyelenggara, Staf, atau Admin Platform.',
    required this.form,
    required this.footer,
  }) : _skeleton = true;

  /// Kalimat pendukung di header (di atas latar gradasi).
  final String? headerSubtitle;

  /// Judul halaman di area putih, mis. `Selamat Datang`.
  final String? title;

  /// Keterangan singkat di bawah judul (opsional).
  final String? description;

  /// Isi formulir (field, pesan error, tombol utama).
  final Widget form;

  /// Tautan navigasi bawah, mis. `Belum punya akun? Daftar Sekarang`.
  final Widget footer;

  /// `true` bila kerangka ini merender placeholder, bukan konten nyata.
  final bool _skeleton;

  @override
  Widget build(BuildContext context) {
    // MediaQuery dibaca di atas Scaffold karena Scaffold menghapus bottom
    // inset untuk body-nya; di sini tinggi keyboard masih terbaca sehingga
    // header dapat mengecil saat keyboard terbuka.
    final media = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final metrics = AuthVisuals.layoutFor(
          constraints.biggest,
          topInset: media.padding.top,
          keyboardInset: media.viewInsets.bottom,
          windowHeight: media.size.height,
        );

        // Gaya tipografi dipakai bersama oleh state nyata dan state skeleton,
        // sehingga blok placeholder diukur dengan metrik font yang sama.
        final TextStyle subtitleStyle = TextStyle(
          color: AppTheme.onBrand.withValues(alpha: 0.92),
          fontSize: metrics.brandSubtitleFontSize,
          height: 1.35,
        );
        final TextStyle titleStyle =
            (Theme.of(context).textTheme.headlineSmall ?? const TextStyle())
                .copyWith(
                  fontSize: metrics.titleFontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  height: 1.15,
                  color: AppTheme.offBlack,
                );
        final TextStyle descriptionStyle = TextStyle(
          color: AppTheme.slateGray,
          fontSize: AppTheme.fontSizeBody,
          height: 1.45,
        );

        final Widget subtitleWidget = _skeleton
            ? AuthTextSkeleton(
                text: headerSubtitle!,
                style: subtitleStyle,
                maxLines: 3,
                color: AuthSkeletonTones.onBrandBar,
              )
            : Text(
                headerSubtitle!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: subtitleStyle,
              );

        final Widget titleWidget = _skeleton
            ? AuthTextSkeleton(text: title!, style: titleStyle)
            : Text(title!, style: titleStyle);

        final String? descriptionText = description;
        final Widget? descriptionWidget = descriptionText == null
            ? null
            : _skeleton
            ? AuthTextSkeleton(text: descriptionText, style: descriptionStyle)
            : Text(descriptionText, style: descriptionStyle);

        // Skala tipografi proporsional layar diterapkan lewat `textScaler`
        // sehingga seluruh teks (judul, input, tombol, error, tautan) mengikuti
        // ukuran layar. Skala aksesibilitas pengguna tetap dihormati karena
        // nilainya digabung, bukan ditimpa.
        return MediaQuery(
          data: media.copyWith(
            textScaler: AuthVisuals.resolveTextScaler(
              media.textScaler,
              metrics.textScale,
            ),
          ),
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            // Header gelap menutup area status bar: ikon status bar dibuat
            // terang agar tetap terbaca (khususnya Android yang default-nya
            // ikon gelap).
            value: SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
            ),
            child: Scaffold(
              // Latar putih penuh: header gradasi menempel di tepi atas dan
              // area formulir menyatu langsung dengan background aplikasi.
              backgroundColor: AppTheme.pureWhite,
              body: _AuthEntrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _AuthHeader(
                      key: const Key('auth-header'),
                      metrics: metrics,
                      subtitle: subtitleWidget,
                      sideInsets: media.padding,
                      skeleton: _skeleton,
                    ),
                    Expanded(
                      child: _AuthFormArea(
                        metrics: metrics,
                        sideInsets: media.padding,
                        bottomInset: media.padding.bottom,
                        child: _AuthFormBody(
                          metrics: metrics,
                          title: titleWidget,
                          description: descriptionWidget,
                          form: form,
                          footer: footer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Fade-in + geser halus saat halaman autentikasi pertama kali dibuka.
class _AuthEntrance extends StatelessWidget {
  const _AuthEntrance({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, value, animatedChild) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 14),
          child: animatedChild,
        ),
      ),
      child: child,
    );
  }
}

/// Header gradasi hitam→oranye dengan tepi bawah bergelombang.
class _AuthHeader extends StatelessWidget {
  const _AuthHeader({
    super.key,
    required this.metrics,
    required this.subtitle,
    required this.sideInsets,
    this.skeleton = false,
  });

  final AuthLayoutMetrics metrics;

  /// Kalimat pendukung header. Pada state skeleton isinya blok placeholder
  /// yang menempati kotak teks yang sama.
  final Widget subtitle;

  /// Padding sistem (notch/status bar) yang harus dihormati konten header.
  final EdgeInsets sideInsets;

  /// `true` bila wordmark dan ilustrasi diganti placeholder.
  final bool skeleton;

  @override
  Widget build(BuildContext context) {
    final bool dense = metrics.denseHeader;
    final double illustration = metrics.illustrationSize;
    return SizedBox(
      height: metrics.headerHeight,
      width: double.infinity,
      child: ClipPath(
        clipper: _WaveHeaderClipper(depth: metrics.waveDepth),
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: AuthVisuals.brandGradient),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double width = constraints.maxWidth;
              final double height = constraints.maxHeight;
              // Konten header (wordmark, kalimat pendukung, ilustrasi). Pada
              // state skeleton seluruh konten ini diberi satu animasi shimmer
              // agar kilau berjalan seirama tanpa menambah ticker per elemen.
              // Dekorasi glow sengaja berada di luar shimmer agar gradasi
              // header tidak ikut tersaput.
              final Widget content = Padding(
                padding: EdgeInsets.fromLTRB(
                  metrics.gutter + sideInsets.left,
                  metrics.topInset + (dense ? 8 : 14),
                  metrics.gutter + sideInsets.right,
                  metrics.headerBottomPadding,
                ),
                child: Align(
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: metrics.brandContentMaxWidth,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              if (skeleton)
                                AuthWordmarkSkeleton(
                                  fontSize: metrics.brandTitleFontSize,
                                )
                              else
                                BrandWordmark(
                                  fontSize: metrics.brandTitleFontSize,
                                  color: AppTheme.pureWhite,
                                ),
                              if (!dense) ...<Widget>[
                                SizedBox(
                                  height: metrics.brandTitleFontSize * 0.24,
                                ),
                                // Flexible menjaga kalimat pendukung tetap
                                // di dalam tinggi header yang tersedia
                                // (layar pendek / teks diperbesar).
                                Flexible(child: subtitle),
                              ],
                            ],
                          ),
                        ),
                        if (illustration > 0) ...<Widget>[
                          SizedBox(width: metrics.gutter),
                          if (skeleton)
                            AuthIllustrationSkeleton(size: illustration)
                          else
                            TicketIllustration(
                              key: const Key('auth-header-illustration'),
                              size: illustration,
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  // Cahaya oranye lembut di kanan atas.
                  Positioned(
                    right: -width * 0.14,
                    top: -height * 0.55,
                    child: _HeaderGlow(
                      size: width * 0.78,
                      color: AuthVisuals.brightAccent,
                      opacity: 0.5,
                    ),
                  ),
                  // Pantulan hangat di kiri bawah agar gradasi tidak datar.
                  Positioned(
                    left: -width * 0.3,
                    bottom: -height * 0.7,
                    child: _HeaderGlow(
                      size: width * 0.9,
                      color: AppTheme.primaryColor,
                      opacity: 0.32,
                    ),
                  ),
                  if (skeleton) AppShimmer(child: content) else content,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Lingkaran cahaya lembut untuk memberi kedalaman pada header.
class _HeaderGlow extends StatelessWidget {
  const _HeaderGlow({
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pemotong header: tepi bawah membentuk gelombang menuju area formulir putih.
class _WaveHeaderClipper extends CustomClipper<Path> {
  const _WaveHeaderClipper({required this.depth});

  /// Kedalaman gelombang (jarak antara puncak dan lembah).
  final double depth;

  @override
  Path getClip(Size size) {
    const int steps = 32;
    final double wave = math.max(2, depth);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0);
    // Digambar dari kanan ke kiri mengikuti satu periode sinus: puncak di
    // sekitar 25 % lebar dan lembah di sekitar 75 %.
    for (var i = 0; i <= steps; i++) {
      final double t = i / steps;
      final double y = size.height - wave - wave * math.sin(2 * math.pi * t);
      path.lineTo(size.width * (1 - t), y);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_WaveHeaderClipper oldClipper) => oldClipper.depth != depth;
}

/// Area formulir putih yang mengisi sisa layar dan dapat di-scroll.
class _AuthFormArea extends StatelessWidget {
  const _AuthFormArea({
    required this.metrics,
    required this.sideInsets,
    required this.bottomInset,
    required this.child,
  });

  final AuthLayoutMetrics metrics;
  final EdgeInsets sideInsets;
  final double bottomInset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double glow = math.max(metrics.size.width * 0.75, 260);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Aksen hangat di sudut kiri bawah (dekoratif, tidak menghalangi input).
        Positioned(
          left: -glow * 0.45,
          bottom: -glow * 0.6,
          child: IgnorePointer(
            child: Container(
              width: glow,
              height: glow,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    AuthVisuals.brightAccent.withValues(alpha: 0.12),
                    AuthVisuals.brightAccent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          key: const Key('auth-form-scroll'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            metrics.gutter + sideInsets.left,
            metrics.bodyTopPadding,
            metrics.gutter + sideInsets.right,
            bottomInset + (metrics.compact ? 20 : 28),
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              key: const Key('auth-form-content'),
              constraints: BoxConstraints(maxWidth: metrics.formMaxWidth),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

/// Judul, keterangan, formulir, dan tautan bawah pada area putih.
class _AuthFormBody extends StatelessWidget {
  const _AuthFormBody({
    required this.metrics,
    required this.title,
    required this.description,
    required this.form,
    required this.footer,
  });

  final AuthLayoutMetrics metrics;

  /// Judul halaman. Pada state skeleton isinya blok placeholder yang menempati
  /// kotak judul yang sama.
  final Widget title;

  /// Keterangan singkat di bawah judul (opsional).
  final Widget? description;
  final Widget form;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    final bool compact = metrics.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        title,
        if (description != null) ...<Widget>[
          SizedBox(height: compact ? 6 : 8),
          description!,
        ],
        SizedBox(height: compact ? 20 : 26),
        form,
        SizedBox(height: compact ? 6 : 10),
        footer,
      ],
    );
  }
}
