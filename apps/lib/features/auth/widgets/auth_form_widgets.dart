import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'auth_visuals.dart';

/// Input teks autentikasi berbentuk pill dengan state normal, fokus, dan error.
///
/// - Latar krem hangat saat normal, putih + cincin oranye saat fokus, dan krem
///   merah saat error (warna diambil dari [AppTheme]).
/// - Ikon prefix/suffix mengikuti state yang sama sehingga aksen berubah halus
///   ketika input mendapatkan fokus.
class AuthTextField extends StatefulWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.icon,
    this.fieldKey,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.onToggleObscure,
    this.visibilityToggleKey,
    this.validator,
    this.onFieldSubmitted,
    this.onChanged,
    this.autofillHints,
    this.helperText,
    this.enabled = true,
    this.forceErrorText,
  });

  final TextEditingController controller;
  final String hintText;
  final IconData icon;

  /// Key ditempatkan pada `TextFormField` agar dapat dipakai pengujian.
  final Key? fieldKey;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final VoidCallback? onToggleObscure;
  final Key? visibilityToggleKey;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onFieldSubmitted;

  /// Dipanggil setiap isian berubah; dipakai layar login untuk menghapus pesan
  /// error dari server begitu pengguna memperbaiki isian.
  final ValueChanged<String>? onChanged;

  final Iterable<String>? autofillHints;

  /// Petunjuk tambahan di bawah input, mis. aturan minimal kata sandi.
  final String? helperText;
  final bool enabled;

  /// Pesan error dari server yang WAJIB ditampilkan pada field ini.
  ///
  /// Berbeda dari [validator], `forceErrorText` langsung dirender oleh
  /// `FormField` tanpa menunggu `Form.validate()`/`autovalidateMode`. Ini
  /// membuat error backend (mis. "Password salah.") tetap muncul walau isian
  /// diisi lewat autofill/paste sehingga flag interaksi Form tidak pernah aktif.
  final String? forceErrorText;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (!mounted || _focused == _focusNode.hasFocus) return;
    setState(() => _focused = _focusNode.hasFocus);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  /// Warna ikon untuk state normal, fokus, error, dan disabled.
  Color _iconColor(Set<WidgetState> states) {
    if (states.contains(WidgetState.error)) return AppTheme.errorColor;
    if (states.contains(WidgetState.focused)) return AppTheme.primaryColor;
    if (states.contains(WidgetState.disabled)) return AppTheme.ashGray;
    return AppTheme.slateGray;
  }

  Color _fillColor(Set<WidgetState> states) {
    if (states.contains(WidgetState.disabled)) return AppTheme.warmLightGray;
    if (states.contains(WidgetState.error)) return AppTheme.softRedBg;
    if (states.contains(WidgetState.focused)) return AppTheme.pureWhite;
    return AuthVisuals.fieldFill;
  }

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AuthVisuals.fieldRadius),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AuthVisuals.fieldRadius),
        // Cincin lembut hanya saat fokus agar aksen terasa hidup tanpa
        // mengubah ukuran layout.
        boxShadow: _focused
            ? <BoxShadow>[
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.16),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset: const Offset(0, 4),
                ),
              ]
            : const <BoxShadow>[],
      ),
      child: TextFormField(
        key: widget.fieldKey,
        controller: widget.controller,
        focusNode: _focusNode,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        textCapitalization: widget.textCapitalization,
        obscureText: widget.obscureText,
        autocorrect: !widget.obscureText,
        enableSuggestions: !widget.obscureText,
        validator: widget.validator,
        forceErrorText: widget.forceErrorText,
        onFieldSubmitted: widget.onFieldSubmitted,
        onChanged: widget.onChanged,
        autofillHints: widget.autofillHints,
        enabled: widget.enabled,
        // Memberi ruang ekstra saat keyboard terbuka agar field aktif tidak
        // menempel pada keyboard.
        scrollPadding: const EdgeInsets.symmetric(vertical: 28),
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: AppTheme.offBlack,
        ),
        decoration: InputDecoration(
          hintText: widget.hintText,
          helperText: widget.helperText,
          helperMaxLines: 2,
          errorMaxLines: 2,
          helperStyle: const TextStyle(
            fontSize: 12,
            height: 1.3,
            color: AppTheme.slateGray,
          ),
          errorStyle: const TextStyle(
            fontSize: 12,
            height: 1.3,
            color: AppTheme.errorColor,
          ),
          filled: true,
          fillColor: WidgetStateColor.resolveWith(_fillColor),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 17,
          ),
          prefixIcon: Icon(widget.icon, size: 20),
          prefixIconColor: WidgetStateColor.resolveWith(_iconColor),
          suffixIconColor: WidgetStateColor.resolveWith(_iconColor),
          suffixIcon: widget.onToggleObscure == null
              ? null
              : IconButton(
                  key: widget.visibilityToggleKey,
                  tooltip: widget.obscureText
                      ? 'Tampilkan kata sandi'
                      : 'Sembunyikan kata sandi',
                  onPressed: widget.onToggleObscure,
                  icon: Icon(
                    widget.obscureText
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                  ),
                ),
          border: _border(Colors.transparent, 1.4),
          enabledBorder: _border(Colors.transparent, 1.4),
          disabledBorder: _border(AppTheme.subtleGray, 1.4),
          focusedBorder: _border(AppTheme.primaryColor, 1.6),
          errorBorder: _border(AppTheme.errorColor, 1.4),
          focusedErrorBorder: _border(AppTheme.errorColor, 1.6),
        ),
      ),
    );
  }
}

/// Tombol utama autentikasi: gradasi hitam→oranye, efek tekan, loading state,
/// dan state disabled selama request berlangsung.
class AuthPrimaryButton extends StatefulWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.buttonKey,
    this.trailingIcon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Key? buttonKey;

  /// Ikon opsional di kanan label (desain referensi memakai panah).
  final IconData? trailingIcon;

  @override
  State<AuthPrimaryButton> createState() => _AuthPrimaryButtonState();
}

class _AuthPrimaryButtonState extends State<AuthPrimaryButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;
    final radius = BorderRadius.circular(AuthVisuals.primaryButtonHeight / 2);
    return Listener(
      onPointerDown: enabled ? (_) => _setPressed(true) : null,
      onPointerUp: enabled ? (_) => _setPressed(false) : null,
      onPointerCancel: enabled ? (_) => _setPressed(false) : null,
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: AuthVisuals.primaryButtonHeight,
          decoration: BoxDecoration(
            gradient: enabled ? AuthVisuals.buttonGradient : null,
            color: enabled ? null : AppTheme.ashGray,
            borderRadius: radius,
            boxShadow: enabled
                ? <BoxShadow>[
                    BoxShadow(
                      color: AppTheme.primaryColor.withValues(
                        alpha: _pressed ? 0.18 : 0.3,
                      ),
                      blurRadius: _pressed ? 10 : 18,
                      offset: Offset(0, _pressed ? 4 : 8),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: FilledButton(
            key: widget.buttonKey,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              foregroundColor: AppTheme.pureWhite,
              disabledForegroundColor: AppTheme.pureWhite,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: radius),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
            onPressed: enabled ? widget.onPressed : null,
            child: widget.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.pureWhite,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(widget.label),
                      if (widget.trailingIcon != null) ...<Widget>[
                        const SizedBox(width: 8),
                        Icon(widget.trailingIcon, size: 18),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Pesan error dari provider/backend, ditampilkan dekat formulir.
///
/// Tingginya dianimasikan sehingga kemunculan/pemunculan pesan tidak membuat
/// layout meloncat.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: text == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.softRedBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.errorColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Icon(
                        Icons.error_outline,
                        size: 18,
                        color: AppTheme.errorColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          text,
                          style: const TextStyle(
                            color: AppTheme.errorColor,
                            fontSize: 13,
                            height: 1.35,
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

/// Catatan informasi netral (bukan error) untuk halaman autentikasi.
class AuthInfoNote extends StatelessWidget {
  const AuthInfoNote({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.info_outline,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.softAmberBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.warningColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: AppTheme.warningColor),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.offBlack,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: AppTheme.offBlack,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pemisah `atau lanjut dengan` dengan garis tipis di kedua sisi.
class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key, this.label = 'atau lanjut dengan'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        const Expanded(
          child: Divider(height: 1, thickness: 1, color: AppTheme.subtleGray),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: AppTheme.slateGray),
          ),
        ),
        const Expanded(
          child: Divider(height: 1, thickness: 1, color: AppTheme.subtleGray),
        ),
      ],
    );
  }
}

/// Tombol sekunder untuk Google (pill, latar krem, logo berwarna).
class AuthGoogleButton extends StatelessWidget {
  const AuthGoogleButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
  });

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final radius = BorderRadius.circular(AuthVisuals.primaryButtonHeight / 2);
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Material(
        color: AuthVisuals.fieldFill,
        borderRadius: radius,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: radius,
          splashColor: AppTheme.primaryColor.withValues(alpha: 0.08),
          highlightColor: AppTheme.primaryColor.withValues(alpha: 0.04),
          child: Container(
            height: AuthVisuals.primaryButtonHeight - 2,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: AppTheme.subtleGray),
            ),
            child: isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _GoogleMark(size: 20),
                      SizedBox(width: 10),
                      Text(
                        'Google',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.offBlack,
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

/// Logo Google berwarna (digambar lokal, tanpa aset eksternal).
class _GoogleMark extends StatelessWidget {
  const _GoogleMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleMarkPainter()),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  // Empat warna resmi logo Google.
  static const List<Color> _colors = <Color>[
    Color(0xFF4285F4),
    Color(0xFF34A853),
    Color(0xFFFBBC05),
    Color(0xFFEA4335),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.23;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    const start = -math.pi * 0.18;
    for (var i = 0; i < _colors.length; i++) {
      canvas.drawArc(
        rect,
        start + i * math.pi / 2,
        math.pi / 2,
        false,
        paint..color = _colors[i],
      );
    }

    // Batang horizontal khas huruf "G".
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.47,
        size.height * 0.44,
        size.width * 0.53,
        stroke,
      ),
      Paint()..color = _colors.first,
    );
  }

  @override
  bool shouldRepaint(_GoogleMarkPainter oldDelegate) => false;
}

/// Bagian `atau lanjut dengan` + tombol Google.
///
/// Dirender hanya bila integrasi Google Sign-In benar-benar tersedia
/// ([AuthCapabilities.googleSignIn]) dan handler nyata diberikan. Tanpa
/// keduanya, bagian ini tidak tampil sama sekali sehingga tidak ada tombol
/// dekoratif pada halaman autentikasi.
class AuthSocialSection extends StatelessWidget {
  const AuthSocialSection({
    super.key,
    this.onGooglePressed,
    this.isLoading = false,
  });

  final VoidCallback? onGooglePressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    if (!AuthCapabilities.googleSignIn || onGooglePressed == null) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 22),
        const AuthDivider(),
        const SizedBox(height: 16),
        AuthGoogleButton(onPressed: onGooglePressed, isLoading: isLoading),
      ],
    );
  }
}

/// Baris opsi tambahan: `Tetap masuk` (kiri) dan `Lupa Password?` (kanan).
class AuthRememberMeRow extends StatelessWidget {
  const AuthRememberMeRow({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onForgotPassword,
    this.checkboxKey,
    this.forgotPasswordKey,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final VoidCallback? onForgotPassword;
  final Key? checkboxKey;
  final Key? forgotPasswordKey;

  @override
  Widget build(BuildContext context) {
    final canToggle = onChanged != null;
    final checkbox = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Checkbox(
          key: checkboxKey,
          value: value,
          onChanged: canToggle
              ? (checked) => onChanged!(checked ?? false)
              : null,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          side: const BorderSide(color: AppTheme.ashGray, width: 1.6),
          fillColor: WidgetStateProperty.resolveWith<Color?>(
            (states) => states.contains(WidgetState.selected)
                ? AppTheme.primaryColor
                : Colors.transparent,
          ),
          checkColor: AppTheme.pureWhite,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: GestureDetector(
            onTap: canToggle ? () => onChanged!(!value) : null,
            behavior: HitTestBehavior.opaque,
            child: const Text(
              'Tetap masuk',
              // Dibiarkan membungkus bila ruang sangat sempit (mis. teks
              // diperbesar) agar tidak terjadi overflow horizontal.
              softWrap: true,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppTheme.offBlack,
              ),
            ),
          ),
        ),
      ],
    );

    final forgotLink = TextButton(
      key: forgotPasswordKey,
      onPressed: onForgotPassword,
      style: TextButton.styleFrom(
        foregroundColor: AppTheme.primaryColor,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
      child: const Text('Lupa Password?'),
    );

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Pada layar sempit label "Tetap masuk" dan tautan "Lupa Password?"
          // tidak cukup dalam satu baris: tautan dipindah ke baris berikutnya
          // agar tidak ada teks terpotong/terlipat per suku kata.
          if (constraints.maxWidth < 330) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Align(alignment: Alignment.centerLeft, child: checkbox),
                Align(alignment: Alignment.centerRight, child: forgotLink),
              ],
            );
          }
          return Row(
            children: <Widget>[
              // `Expanded` menjaga grup checkbox tetap di dalam lebar tersedia
              // sehingga tautan kanan tidak pernah mendorong layout overflow.
              Expanded(child: checkbox),
              forgotLink,
            ],
          );
        },
      ),
    );
  }
}

/// Tautan navigasi bawah: pertanyaan + aksi berwarna aksen.
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.question,
    required this.action,
    required this.onPressed,
  });

  final String question;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          question,
          style: const TextStyle(color: AppTheme.slateGray, fontSize: 13.5),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: AppTheme.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            minimumSize: const Size(0, 40),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(action),
        ),
      ],
    );
  }
}
