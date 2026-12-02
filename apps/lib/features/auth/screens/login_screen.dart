import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/validators/input_validator.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../widgets/auth_form_widgets.dart';
import '../widgets/auth_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.redirectRoute});

  /// Tujuan setelah login berhasil. Dipakai deep link seperti `/invite/:token`
  /// agar pengguna kembali ke halaman yang diminta (D1-1).
  final String? redirectRoute;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identity = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  /// Penanda posisi banner error agar halaman dapat menggulir ke pesan
  /// kegagalan login. Tanpa ini, pada layar pendek atau saat keyboard masih
  /// terbuka pengguna bisa tidak melihat pesan sama sekali.
  final _errorBannerKey = GlobalKey();

  /// Validasi baru dijalankan setelah pengguna menekan `Masuk`; sebelum itu
  /// tidak ada peringatan yang muncul saat halaman dibuka atau saat mengetik.
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  /// Pesan error dari backend untuk masing-masing field (mis. "Akun tidak
  /// ditemukan." pada identitas dan "Password salah." pada password).
  String? _identityError;
  String? _passwordError;

  @override
  void dispose() {
    _identity.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Menghapus pesan error server pada satu field begitu pengguna mengubahnya,
  /// lalu memvalidasi ulang agar pesan yang tersisa selalu relevan.
  void _clearFieldError({required bool identity}) {
    final auth = context.read<AuthProvider>();
    // Banner ikut dibersihkan agar pesan lama tidak tertinggal saat pengguna
    // memperbaiki isian.
    auth.clearError();
    if (identity ? _identityError == null : _passwordError == null) return;
    setState(() {
      if (identity) {
        _identityError = null;
      } else {
        _passwordError = null;
      }
    });
    _formKey.currentState?.validate();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    // Cegah pengiriman berulang saat request masih berjalan.
    if (auth.isLoading) return;
    // Pesan error dari percobaan sebelumnya tidak ditampilkan lagi.
    auth.clearError();
    setState(() {
      _identityError = null;
      _passwordError = null;
      // Setelah percobaan pertama, pesan validasi ikut diperbarui saat isian
      // diperbaiki (bukan muncul sebelum tombol ditekan).
      _autovalidateMode = AutovalidateMode.onUserInteraction;
    });
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    // Navigator diambil sebelum `await`: setelah login berhasil AuthGate
    // mengganti LoginScreen dengan dashboard sehingga context layar ini lepas.
    final navigator = Navigator.of(context);
    // Identitas dikirim apa adanya: backend menerima email ATAU username.
    final identity = _identity.text.trim();
    final success = await auth.login(email: identity, password: _password.text);
    if (!success) {
      if (!mounted) return;
      // Pesan ditempatkan pada field yang dilaporkan provider (identitas atau
      // password) DAN tetap ditampilkan pada banner. Dua jalur ini sengaja
      // dipakai bersama: `forceErrorText` menjamin teks merah tampil di field
      // tanpa bergantung pada autovalidate, sedangkan banner menjamin pengguna
      // melihat pesan walau field yang salah berada di luar area pandang.
      final fieldError = auth.error;
      if (fieldError != null) {
        setState(() {
          switch (auth.errorField) {
            case AuthErrorField.identity:
              _identityError = fieldError;
            case AuthErrorField.password:
              _passwordError = fieldError;
            case AuthErrorField.form:
            case null:
              break;
          }
        });
        _revealError();
      }
      return;
    }
    if (!navigator.mounted) return;
    final redirect = widget.redirectRoute;
    // AuthGate (`/`) mengarahkan ke dashboard sesuai role pengguna; deep link
    // yang eksplisit tetap diprioritaskan.
    navigator.pushNamedAndRemoveUntil(
      redirect != null && redirect.isNotEmpty ? redirect : AppRoutes.initial,
      (_) => false,
    );
  }

  /// Menggulir halaman ke banner error setelah kegagalan login.
  ///
  /// Dijalankan setelah frame agar tinggi banner (yang dianimasikan
  /// [AuthErrorBanner]) sudah terukur, sehingga pesan dijamin berada di area
  /// pandang — termasuk pada layar pendek atau saat keyboard masih terbuka.
  void _revealError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bannerContext = _errorBannerKey.currentContext;
      if (bannerContext == null) return;
      Scrollable.ensureVisible(
        bannerContext,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: 0.5,
      );
    });
  }

  void _openForgotPassword() {
    Navigator.pushNamed(context, AppRoutes.forgotPassword);
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      headerSubtitle: 'Kelola event, terbitkan tiket, dan atur peserta dalam satu platform.',
      title: 'Selamat Datang',
      description: 'Masuk sebagai Penyelenggara, Staf, atau Admin Platform.',
      form: Form(
        key: _formKey,
        // `disabled` → tidak ada peringatan sebelum tombol Masuk ditekan.
        autovalidateMode: _autovalidateMode,
        child: Consumer<AuthProvider>(
          builder: (context, auth, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AuthTextField(
                fieldKey: const Key('login-identity-field'),
                controller: _identity,
                hintText: 'Email atau Username',
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.username],
                enabled: !auth.isLoading,
                onChanged: (_) => _clearFieldError(identity: true),
                // `forceErrorText` menampilkan pesan dari server secara
                // deterministik (tanpa menunggu Form.validate()).
                forceErrorText: _identityError,
                validator: (value) => InputValidator.required(
                  value,
                  field: 'Email atau username',
                ),
              ),
              const SizedBox(height: 14),
              AuthTextField(
                fieldKey: const Key('login-password-field'),
                controller: _password,
                hintText: 'Password',
                icon: Icons.lock_outline,
                obscureText: _obscure,
                onToggleObscure: () => setState(() => _obscure = !_obscure),
                visibilityToggleKey: const Key(
                  'login-password-visibility-toggle',
                ),
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.password],
                enabled: !auth.isLoading,
                onChanged: (_) => _clearFieldError(identity: false),
                onFieldSubmitted: (_) => _submit(),
                forceErrorText: _passwordError,
                validator: (value) =>
                    InputValidator.required(value, field: 'Password'),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('login-forgot-password-link'),
                    onPressed: auth.isLoading ? null : _openForgotPassword,
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size(0, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: AppTheme.fontSizeLabel,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Lupa Password?'),
                  ),
                ),
              ),
              // Banner selalu menampilkan pesan kegagalan login apa pun, agar
              // pengguna tidak pernah melihat "tidak terjadi apa-apa" ketika
              // kredensial ditolak. Pesan yang sama juga ditandai merah pada
              // field terkait (identitas/password).
              KeyedSubtree(
                key: _errorBannerKey,
                child: AuthErrorBanner(message: auth.error),
              ),
              const SizedBox(height: 18),
              AuthPrimaryButton(
                buttonKey: const Key('login-submit-button'),
                label: 'Masuk',
                trailingIcon: Icons.arrow_forward,
                isLoading: auth.isLoading,
                onPressed: _submit,
              ),
              // `atau lanjut dengan` + tombol Google hanya dirender bila
              // integrasi Google Sign-In benar-benar tersedia.
              const AuthSocialSection(),
            ],
          ),
        ),
      ),
      footer: AuthFooterLink(
        question: 'Belum punya akun?',
        action: 'Daftar Sekarang',
        onPressed: () => Navigator.pushNamed(context, AppRoutes.register),
      ),
    );
  }
}
