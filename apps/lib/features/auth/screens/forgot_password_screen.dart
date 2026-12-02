import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../routes/app_routes.dart';
import '../widgets/auth_form_widgets.dart';
import '../widgets/auth_shell.dart';

/// Halaman bantuan akses akun (`/forgot-password`).
///
/// Backend E Ticket belum menyediakan endpoint pemulihan kata sandi
/// (`POST /api/auth/forgot-password` atau reset token), sehingga halaman ini
/// **tidak** memalsukan proses reset. Halaman menjelaskan keterbatasan tersebut
/// dan memberi langkah nyata yang dapat ditempuh pengguna. Setelah endpoint
/// tersedia, formulir email + kirim tautan reset dapat ditambahkan di sini.
class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  /// Kembali ke Login: `pop` bila dibuka dari Login, atau ganti route bila
  /// halaman dibuka langsung melalui tautan `/forgot-password`.
  void _backToLogin(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    navigator.pushReplacementNamed(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      headerSubtitle: 'Bantuan mengakses kembali akun E Ticket.',
      title: 'Lupa Password',
      description:
          'Pemulihan kata sandi mandiri belum tersedia. Berikut langkah yang '
          'dapat Anda tempuh.',
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const AuthInfoNote(
            title: 'Belum didukung backend',
            message:
                'Server E Ticket belum memiliki endpoint pemulihan kata sandi, '
                'sehingga aplikasi tidak dapat mengirim tautan atau kode reset.',
          ),
          const SizedBox(height: 16),
          const Text(
            'Langkah yang dapat dilakukan',
            style: TextStyle(
              fontSize: AppTheme.fontSizeBodyLarge,
              fontWeight: FontWeight.w600,
              color: AppTheme.offBlack,
            ),
          ),
          const SizedBox(height: 10),
          const _RecoveryStep(
            number: '1',
            text:
                'Periksa kembali email atau username dan kata sandi Anda. Kata '
                'sandi membedakan huruf besar dan kecil.',
          ),
          const _RecoveryStep(
            number: '2',
            text:
                'Hubungi Administrator Platform melalui kanal dukungan untuk '
                'meminta bantuan pemulihan akses akun.',
          ),
          const _RecoveryStep(
            number: '3',
            text:
                'Staf panitia dapat membuka scanner melalui tautan undangan dan '
                'kode akses dari penyelenggara tanpa kata sandi.',
          ),
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 10),
          AuthPrimaryButton(
            buttonKey: const Key('forgot-password-back-button'),
            label: 'Kembali ke Login',
            onPressed: () => _backToLogin(context),
          ),
          const SizedBox(height: 4),
          AuthFooterLink(
            question: 'Sudah ingat kata sandi?',
            action: 'Masuk',
            onPressed: () => _backToLogin(context),
          ),
        ],
      ),
    );
  }
}

/// Satu langkah bernomor pada halaman bantuan akses akun.
class _RecoveryStep extends StatelessWidget {
  const _RecoveryStep({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.softTerracottaBg,
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.subtleGray),
            ),
            child: Text(
              number,
              style: const TextStyle(
                fontSize: AppTheme.fontSizeCaption,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: AppTheme.fontSizeLabel,
                height: 1.5,
                color: AppTheme.slateGray,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
