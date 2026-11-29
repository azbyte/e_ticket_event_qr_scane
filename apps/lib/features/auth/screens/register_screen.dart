import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/validators/input_validator.dart';
import '../../../providers/auth_provider.dart';
import '../../../routes/app_routes.dart';
import '../widgets/auth_form_widgets.dart';
import '../widgets/auth_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  /// Kembali ke Login: `pop` bila halaman dibuka dari Login, atau ganti route
  /// bila Register dibuka langsung (mis. tautan `/register`).
  void _goToLogin() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushReplacementNamed(AppRoutes.login);
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    // Cegah pengiriman berulang saat request masih berjalan.
    if (auth.isLoading) return;
    // Pesan error dari percobaan sebelumnya tidak ditampilkan lagi.
    auth.clearError();
    if (!_formKey.currentState!.validate()) {
      setState(() {});
      return;
    }
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final success = await auth.register(
      name: _name.text,
      email: _email.text.trim(),
      password: _password.text,
    );
    if (!mounted) return;
    // Pesan gagal ditampilkan AuthErrorBanner dari `auth.error`.
    if (!success) return;
    // Akun Organizer berhasil dibuat: beri konfirmasi lalu arahkan ke halaman
    // yang sesuai dengan role yang dikembalikan server (AuthGate / dashboard).
    messenger.showSnackBar(
      const SnackBar(content: Text('Akun penyelenggara berhasil dibuat.')),
    );
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.initial, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      headerSubtitle: 'Mulai kelola event dan tiket Anda dalam satu platform.',
      title: 'Daftar Akun',
      description:
          'Akun baru terdaftar sebagai Penyelenggara Acara. Hak Admin '
          'diberikan oleh administrator platform.',
      form: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Consumer<AuthProvider>(
          builder: (context, auth, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AuthTextField(
                fieldKey: const Key('register-name-field'),
                controller: _name,
                hintText: 'Nama Lengkap',
                icon: Icons.person_outline,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const <String>[AutofillHints.name],
                enabled: !auth.isLoading,
                validator: (value) =>
                    InputValidator.required(value, field: 'Nama lengkap'),
              ),
              const SizedBox(height: 14),
              AuthTextField(
                fieldKey: const Key('register-email-field'),
                controller: _email,
                hintText: 'Email',
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.email],
                enabled: !auth.isLoading,
                validator: InputValidator.email,
              ),
              const SizedBox(height: 14),
              AuthTextField(
                fieldKey: const Key('register-password-field'),
                controller: _password,
                hintText: 'Password',
                icon: Icons.lock_outline,
                obscureText: _obscurePassword,
                onToggleObscure: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                visibilityToggleKey: const Key(
                  'register-password-visibility-toggle',
                ),
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.newPassword],
                enabled: !auth.isLoading,
                // Sama dengan aturan backend: minimal 6 karakter.
                helperText: 'Minimal 6 karakter.',
                validator: InputValidator.password,
              ),
              const SizedBox(height: 14),
              AuthTextField(
                fieldKey: const Key('register-confirm-password-field'),
                controller: _confirmPassword,
                hintText: 'Konfirmasi Password',
                icon: Icons.lock_outline,
                obscureText: _obscureConfirmPassword,
                onToggleObscure: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
                visibilityToggleKey: const Key(
                  'register-confirm-password-visibility-toggle',
                ),
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.newPassword],
                enabled: !auth.isLoading,
                onFieldSubmitted: (_) => _submit(),
                validator: (value) =>
                    InputValidator.confirmPassword(value, _password.text),
              ),
              AuthErrorBanner(message: auth.error),
              const SizedBox(height: 18),
              AuthPrimaryButton(
                buttonKey: const Key('register-submit-button'),
                label: 'Daftar',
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
        question: 'Sudah punya akun?',
        action: 'Masuk',
        onPressed: _goToLogin,
      ),
    );
  }
}
