import 'dart:async';

import 'package:e_ticket_event_qr_scane/app.dart';
import 'package:e_ticket_event_qr_scane/core/errors/app_exception.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/auth/screens/forgot_password_screen.dart';
import 'package:e_ticket_event_qr_scane/features/auth/screens/login_screen.dart';
import 'package:e_ticket_event_qr_scane/features/auth/screens/register_screen.dart';
import 'package:e_ticket_event_qr_scane/features/auth/widgets/auth_form_widgets.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Auth service palsu: tidak menghubungi backend, tetapi memakai kontrak
/// `AuthProvider` yang sama dengan produksi.
class _FakeAuthService extends AuthService {
  _FakeAuthService({this.errorMessage, this.errorCode, this.pending});

  final String? errorMessage;

  /// Kode mesin opsional (mis. `ACCOUNT_NOT_FOUND`, `INVALID_PASSWORD`).
  final String? errorCode;
  final Completer<void>? pending;
  int loginCalls = 0;
  int registerCalls = 0;

  /// Nilai `persistSession` yang diteruskan layar ke provider/service.
  final List<bool> persistSessionValues = <bool>[];

  @override
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
    bool persistSession = true,
  }) async {
    loginCalls += 1;
    persistSessionValues.add(persistSession);
    if (pending != null) await pending!.future;
    if (errorMessage != null) {
      throw AuthException(errorMessage!, statusCode: 401, code: errorCode);
    }
    return _user(email: email);
  }

  @override
  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    registerCalls += 1;
    if (pending != null) await pending!.future;
    if (errorMessage != null) throw AuthException(errorMessage!);
    return _user(email: email, name: name);
  }

  Map<String, dynamic> _user({
    required String email,
    String name = 'Pengguna',
  }) {
    return <String, dynamic>{
      'id': 'user-1',
      'name': name,
      'email': email,
      'username': 'pengguna',
      'role': 'organizer',
    };
  }
}

Widget _app({
  required Widget home,
  AuthService? service,
  Map<String, WidgetBuilder> routes = const <String, WidgetBuilder>{},
}) {
  return ChangeNotifierProvider<AuthProvider>(
    create: (_) => AuthProvider(service ?? _FakeAuthService()),
    child: MaterialApp(theme: AppTheme.lightTheme, home: home, routes: routes),
  );
}

/// Mengatur ukuran layar logis untuk menguji mobile dan web.
void _setScreen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

bool _isObscured(WidgetTester tester, Key fieldKey) {
  return tester
      .widget<EditableText>(
        find.descendant(
          of: find.byKey(fieldKey),
          matching: find.byType(EditableText),
        ),
      )
      .obscureText;
}

void main() {
  testWidgets('Login menampilkan header, judul, dan field sesuai desain', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const LoginScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Selamat Datang'), findsOneWidget);
    expect(
      find.text(
        'Kelola event, terbitkan tiket, dan atur peserta dalam satu platform.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('login-identity-field')), findsOneWidget);
    expect(find.byKey(const Key('login-password-field')), findsOneWidget);
    expect(find.byKey(const Key('login-submit-button')), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Belum punya akun?'), findsOneWidget);
    expect(find.text('Daftar Sekarang'), findsOneWidget);
    // Opsi tambahan sesuai desain.
    expect(find.text('Tetap masuk'), findsOneWidget);
    expect(find.text('Lupa Password?'), findsOneWidget);
    expect(find.byKey(const Key('login-remember-me-checkbox')), findsOneWidget);
    // Diagnostik koneksi server sudah dihapus dari halaman login.
    expect(find.text('Cek koneksi server'), findsNothing);
    // Google Sign-In belum tersedia di proyek: tombol dan pemisahnya tidak
    // dirender agar tidak ada kontrol dekoratif.
    expect(find.text('Google'), findsNothing);
    expect(find.text('atau lanjut dengan'), findsNothing);
  });

  testWidgets('Login menolak field kosong dengan pesan validasi', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const LoginScreen()));
    await tester.pumpAndSettle();

    await _tap(tester, find.byKey(const Key('login-submit-button')));

    expect(find.text('Email atau username wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
  });

  testWidgets('Password login tersembunyi dan dapat ditampilkan', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const LoginScreen()));
    await tester.pumpAndSettle();

    const field = Key('login-password-field');
    expect(_isObscured(tester, field), isTrue);

    await _tap(
      tester,
      find.byKey(const Key('login-password-visibility-toggle')),
    );
    expect(_isObscured(tester, field), isFalse);
  });

  testWidgets('Peringatan validasi hanya muncul setelah tombol Masuk ditekan', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const LoginScreen()));
    await tester.pumpAndSettle();

    // Halaman baru dibuka: belum ada peringatan apa pun.
    expect(find.text('Email atau username wajib diisi.'), findsNothing);
    expect(find.text('Password wajib diisi.'), findsNothing);

    // Mengetik lalu mengosongkan isian belum memunculkan peringatan.
    await tester.enterText(
      find.byKey(const Key('login-identity-field')),
      'organizer',
    );
    await tester.enterText(find.byKey(const Key('login-identity-field')), '');
    await tester.pumpAndSettle();
    expect(find.text('Email atau username wajib diisi.'), findsNothing);
    expect(find.text('Password wajib diisi.'), findsNothing);

    // Setelah tombol Masuk ditekan, peringatan tampil.
    await _tap(tester, find.byKey(const Key('login-submit-button')));
    expect(find.text('Email atau username wajib diisi.'), findsOneWidget);
    expect(find.text('Password wajib diisi.'), findsOneWidget);
  });

  testWidgets(
    'Login gagal karena akun tidak ditemukan menandai field identitas',
    (tester) async {
      _setScreen(tester, const Size(390, 844));
      final service = _FakeAuthService(
        errorMessage: 'Account not found',
        errorCode: 'ACCOUNT_NOT_FOUND',
      );
      await tester.pumpWidget(
        _app(home: const LoginScreen(), service: service),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login-identity-field')),
        'tidak-terdaftar@event.com',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'rahasia123',
      );
      await _tap(tester, find.byKey(const Key('login-submit-button')));

      // Pesan tampil di dua tempat agar tidak mungkin terlewat: teks merah di
      // bawah field identitas DAN banner di atas tombol Masuk.
      expect(find.text('Akun tidak ditemukan.'), findsNWidgets(2));

      final inline = find.descendant(
        of: find.byKey(const Key('login-identity-field')),
        matching: find.text('Akun tidak ditemukan.'),
      );
      expect(inline, findsOneWidget);
      expect(tester.widget<Text>(inline).style?.color, AppTheme.errorColor);
      expect(
        find.descendant(
          of: find.byType(AuthErrorBanner),
          matching: find.text('Akun tidak ditemukan.'),
        ),
        findsOneWidget,
      );

      // Password tidak ikut disalahkan.
      expect(find.text('Password salah.'), findsNothing);
      expect(service.loginCalls, 1);
    },
  );

  testWidgets('Login gagal karena password salah menandai field password', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    final service = _FakeAuthService(
      errorMessage: 'Incorrect password',
      errorCode: 'INVALID_PASSWORD',
    );
    await tester.pumpWidget(_app(home: const LoginScreen(), service: service));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-identity-field')),
      'organizer@event.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      'salah123',
    );
    await _tap(tester, find.byKey(const Key('login-submit-button')));

    // Password salah: teks merah pada field password + banner di atas tombol.
    expect(find.text('Password salah.'), findsNWidgets(2));
    final inline = find.descendant(
      of: find.byKey(const Key('login-password-field')),
      matching: find.text('Password salah.'),
    );
    expect(inline, findsOneWidget);
    expect(tester.widget<Text>(inline).style?.color, AppTheme.errorColor);
    // Regresi: pesan wajib tersedia lewat `forceErrorText` sehingga tetap
    // tampil walau Form tidak pernah menandai interaksi pengguna (autofill).
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('login-password-field')))
          .forceErrorText,
      'Password salah.',
    );
    expect(
      find.descendant(
        of: find.byType(AuthErrorBanner),
        matching: find.text('Password salah.'),
      ),
      findsOneWidget,
    );
    expect(find.text('Akun tidak ditemukan.'), findsNothing);
  });

  testWidgets('Pesan error field hilang setelah isian diperbaiki', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    final service = _FakeAuthService(
      errorMessage: 'Incorrect password',
      errorCode: 'INVALID_PASSWORD',
    );
    await tester.pumpWidget(_app(home: const LoginScreen(), service: service));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-identity-field')),
      'organizer@event.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      'salah123',
    );
    await _tap(tester, find.byKey(const Key('login-submit-button')));
    expect(find.text('Password salah.'), findsNWidgets(2));

    // Pengguna memperbaiki password: pesan lama tidak lagi ditampilkan.
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      'rahasia123',
    );
    await tester.pumpAndSettle();
    expect(find.text('Password salah.'), findsNothing);
  });

  testWidgets('Pesan error field tidak overflow di layar kecil', (
    tester,
  ) async {
    for (final size in <Size>[const Size(320, 568), const Size(360, 640)]) {
      _setScreen(tester, size);
      await tester.pumpWidget(_app(home: const LoginScreen()));
      await tester.pumpAndSettle();

      // Dua pesan validasi tampil bersamaan setelah tombol Masuk ditekan.
      await _tap(tester, find.byKey(const Key('login-submit-button')));
      expect(tester.takeException(), isNull, reason: 'Validasi $size');

      // Tombol tetap dapat dijangkau dengan scroll.
      await tester.ensureVisible(find.byKey(const Key('login-submit-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Scroll $size');
    }
  });

  testWidgets(
    'Pesan backend lama "Invalid credentials" tampil dalam Bahasa Indonesia',
    (tester) async {
      _setScreen(tester, const Size(390, 844));
      // Backend lama membalas 401 tanpa `code` dan dengan pesan Inggris.
      final service = _FakeAuthService(errorMessage: 'Invalid credentials');
      await tester.pumpWidget(
        _app(home: const LoginScreen(), service: service),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login-identity-field')),
        'organizer@event.com',
      );
      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'salah123',
      );
      await _tap(tester, find.byKey(const Key('login-submit-button')));

      // Pesan tidak dibiarkan dalam bahasa Inggris dan tetap terlihat pengguna.
      expect(find.text('Invalid credentials'), findsNothing);
      expect(find.text('Email/username atau password salah.'), findsOneWidget);
    },
  );

  testWidgets('AuthGate tidak mengganti LoginScreen saat percobaan login', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    final pending = Completer<void>();
    final service = _FakeAuthService(
      pending: pending,
      errorMessage: 'Incorrect password',
      errorCode: 'INVALID_PASSWORD',
    );
    await tester.pumpWidget(_app(home: const AuthGate(), service: service));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-identity-field')),
      'organizer@event.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      'salah123',
    );

    // Tekan tanpa `pumpAndSettle` karena indikator loading beranimasi terus.
    final submit = find.byKey(const Key('login-submit-button'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pump();

    // Selama request berjalan, form login TETAP terpasang (bukan layar
    // loading penuh). Ini yang sebelumnya membuat isian dan pesan error hilang.
    expect(find.byKey(const Key('login-identity-field')), findsOneWidget);
    expect(find.byKey(const Key('login-password-field')), findsOneWidget);

    pending.complete();
    await tester.pumpAndSettle();

    // Setelah gagal: pesan tampil di field password dan di banner, isian tetap
    // ada sehingga pengguna tidak perlu mengetik ulang.
    expect(find.text('Password salah.'), findsNWidgets(2));
    expect(find.byKey(const Key('login-password-field')), findsOneWidget);
  });

  testWidgets('Error umum (jaringan) tetap tampil sebagai banner', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    final service = _FakeAuthService(
      errorMessage: 'Tidak dapat terhubung ke server (http://127.0.0.1:5000).',
    );
    await tester.pumpWidget(_app(home: const LoginScreen(), service: service));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-identity-field')),
      'organizer@event.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      'rahasia123',
    );
    await _tap(tester, find.byKey(const Key('login-submit-button')));

    expect(
      find.text('Tidak dapat terhubung ke server (http://127.0.0.1:5000).'),
      findsOneWidget,
    );
    expect(find.text('Password salah.'), findsNothing);
    expect(find.text('Akun tidak ditemukan.'), findsNothing);
  });

  testWidgets('Tombol Masuk menampilkan loading dan mencegah kirim ganda', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    final pending = Completer<void>();
    final service = _FakeAuthService(pending: pending);
    await tester.pumpWidget(_app(home: const LoginScreen(), service: service));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-identity-field')),
      'organizer@event.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      'rahasia123',
    );

    final button = find.byKey(const Key('login-submit-button'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();

    expect(
      tester.widget<FilledButton>(button).onPressed,
      isNull,
      reason: 'Tombol harus disabled selama proses login berjalan.',
    );
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    pending.complete();
    await tester.pumpAndSettle();
    expect(service.loginCalls, 1);
    // Selesaikan durasi SnackBar agar tidak ada timer tersisa pada test.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Register memiliki empat field dan validasi konfirmasi password',
    (tester) async {
      _setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(_app(home: const RegisterScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Daftar Akun'), findsOneWidget);
      expect(find.byKey(const Key('register-name-field')), findsOneWidget);
      expect(find.byKey(const Key('register-email-field')), findsOneWidget);
      expect(find.byKey(const Key('register-password-field')), findsOneWidget);
      expect(
        find.byKey(const Key('register-confirm-password-field')),
        findsOneWidget,
      );
      expect(find.text('Google'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('register-name-field')),
        'Budi Santoso',
      );
      await tester.enterText(
        find.byKey(const Key('register-email-field')),
        'budi@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('register-password-field')),
        'rahasia123',
      );
      await tester.enterText(
        find.byKey(const Key('register-confirm-password-field')),
        'rahasia124',
      );
      await _tap(tester, find.byKey(const Key('register-submit-button')));

      expect(find.text('Verifikasi kata sandi tidak cocok.'), findsOneWidget);
    },
  );

  testWidgets('Register memvalidasi format email', (tester) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const RegisterScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('register-name-field')),
      'Budi Santoso',
    );
    await tester.enterText(
      find.byKey(const Key('register-email-field')),
      'bukan-email',
    );
    await _tap(tester, find.byKey(const Key('register-submit-button')));

    expect(find.text('Format email tidak valid.'), findsOneWidget);
  });

  testWidgets('Navigasi Login ke Register dan kembali berfungsi', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(
      _app(
        home: const LoginScreen(),
        routes: <String, WidgetBuilder>{
          AppRoutes.register: (_) => const RegisterScreen(),
        },
      ),
    );
    await tester.pumpAndSettle();

    await _tap(tester, find.text('Daftar Sekarang'));
    expect(find.text('Daftar Akun'), findsOneWidget);

    await _tap(tester, find.text('Masuk'));
    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('Opsi Tetap masuk diteruskan sebagai persistensi sesi', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    final service = _FakeAuthService();
    await tester.pumpWidget(_app(home: const LoginScreen(), service: service));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-identity-field')),
      'organizer@event.com',
    );
    await tester.enterText(
      find.byKey(const Key('login-password-field')),
      'rahasia123',
    );
    // Default desain: "Tetap masuk" aktif.
    expect(
      tester
          .widget<Checkbox>(find.byKey(const Key('login-remember-me-checkbox')))
          .value,
      isTrue,
    );

    await _tap(tester, find.byKey(const Key('login-remember-me-checkbox')));
    await _tap(tester, find.byKey(const Key('login-submit-button')));

    expect(service.persistSessionValues, <bool>[false]);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('Lupa Password membuka halaman bantuan yang jujur', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(
      _app(
        home: const LoginScreen(),
        routes: <String, WidgetBuilder>{
          AppRoutes.forgotPassword: (_) => const ForgotPasswordScreen(),
        },
      ),
    );
    await tester.pumpAndSettle();

    await _tap(tester, find.text('Lupa Password?'));

    expect(find.text('Belum didukung backend'), findsOneWidget);
    expect(find.text('Langkah yang dapat dilakukan'), findsOneWidget);
    // Tidak ada formulir reset palsu pada halaman ini.
    expect(find.byType(TextFormField), findsNothing);

    await _tap(tester, find.byKey(const Key('forgot-password-back-button')));
    expect(find.text('Selamat Datang'), findsOneWidget);
  });

  testWidgets('Layout tidak overflow pada berbagai ukuran layar', (
    tester,
  ) async {
    const sizes = <Size>[
      Size(320, 568), // ponsel kecil
      Size(360, 640), // ponsel umum
      Size(390, 844), // ponsel tinggi
      Size(412, 915), // ponsel besar
      Size(768, 1024), // tablet portrait
      Size(1024, 768), // tablet landscape / web
      Size(1440, 900), // web desktop
      Size(844, 390), // ponsel landscape (tinggi pendek)
    ];
    for (final size in sizes) {
      _setScreen(tester, size);
      for (final screen in <Widget>[
        const LoginScreen(),
        const RegisterScreen(),
      ]) {
        await tester.pumpWidget(_app(home: screen));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Ukuran $size');

        // Tombol utama harus tetap dapat dijangkau (halaman dapat di-scroll).
        final button = find.byType(AuthPrimaryButton);
        expect(button, findsOneWidget);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Ukuran $size');
      }
    }
  });

  testWidgets('Formulir tetap dapat diakses saat keyboard terbuka', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const RegisterScreen()));
    await tester.pumpAndSettle();

    // Simulasi keyboard ponsel menutupi 320 px bagian bawah layar.
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    final confirm = find.byKey(const Key('register-confirm-password-field'));
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('register-submit-button')), findsOneWidget);
  });

  testWidgets('Keyboard terbuka tidak overflow di ponsel kecil & landscape', (
    tester,
  ) async {
    // Kombinasi paling rawan: layar pendek + keyboard menutupi sebagian besar
    // tinggi, termasuk ponsel landscape yang headernya menyusut drastis.
    final cases = <(Size, double)>[
      (const Size(320, 568), 260),
      (const Size(360, 640), 300),
      (const Size(844, 390), 200),
      (const Size(1024, 768), 320),
    ];
    for (final (size, keyboard) in cases) {
      _setScreen(tester, size);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.resetViewInsets);
      for (final screen in <Widget>[
        const LoginScreen(),
        const RegisterScreen(),
      ]) {
        await tester.pumpWidget(_app(home: screen));
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Keyboard $keyboard px pada $size',
        );
        // Field dan tombol utama tetap dapat dijangkau lewat scroll.
        await tester.ensureVisible(find.byType(AuthPrimaryButton));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Ukuran $size');
      }
    }
  });

  testWidgets('Layout tetap aman saat ukuran teks diperbesar', (tester) async {
    _setScreen(tester, const Size(320, 568));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: _app(home: const LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: _app(home: const RegisterScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ukuran teks menyesuaikan besar layar secara proporsional', (
    tester,
  ) async {
    // Tinggi paragraf mewakili ukuran font efektif setelah textScaler.
    Future<double> titleHeight(Size size) async {
      _setScreen(tester, size);
      await tester.pumpWidget(_app(home: const LoginScreen()));
      await tester.pumpAndSettle();
      return tester.getSize(find.text('Selamat Datang')).height;
    }

    final small = await titleHeight(const Size(320, 568));
    final baseline = await titleHeight(const Size(390, 844));
    final large = await titleHeight(const Size(430, 932));

    // Layar kecil → teks lebih kecil; layar besar → teks lebih besar.
    expect(small, lessThan(baseline), reason: '320 px harus lebih kecil');
    expect(large, greaterThan(baseline), reason: '430 px harus lebih besar');

    // Proporsi tetap wajar (bukan berubah drastis antar ukuran HP).
    final smallRatio = small / baseline;
    final largeRatio = large / baseline;
    expect(smallRatio, inInclusiveRange(0.85, 0.98));
    expect(largeRatio, inInclusiveRange(1.02, 1.2));
  });

  testWidgets('Skala teks tetap mengikuti pengaturan aksesibilitas pengguna', (
    tester,
  ) async {
    Future<double> heightWithScaler(double factor) async {
      _setScreen(tester, const Size(390, 844));
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(factor)),
          child: _app(home: const LoginScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.text('Selamat Datang')).height;
    }

    final normal = await heightWithScaler(1);
    final enlarged = await heightWithScaler(1.3);
    expect(enlarged, greaterThan(normal));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Teks besar tidak overflow di layar kecil dan tablet', (
    tester,
  ) async {
    for (final size in <Size>[
      const Size(320, 568),
      const Size(430, 932),
      const Size(768, 1024),
      const Size(1440, 900),
    ]) {
      _setScreen(tester, size);
      await tester.pumpWidget(_app(home: const LoginScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Login $size');

      await tester.pumpWidget(_app(home: const RegisterScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Register $size');
    }
  });

  testWidgets('Login memakai layout full-screen tanpa kartu di tengah', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const LoginScreen()));
    await tester.pumpAndSettle();

    final header = find.byKey(const Key('auth-header'));
    expect(header, findsOneWidget);
    final headerSize = tester.getSize(header);
    // Header memenuhi lebar layar dan menjadi bagian utama desain.
    expect(headerSize.width, 390);
    expect(headerSize.height, greaterThan(844 * 0.25));
    expect(headerSize.height, lessThan(844 * 0.45));
    // Ilustrasi tiket tampil pada ponsel.
    expect(find.byKey(const Key('auth-header-illustration')), findsOneWidget);
    // Tidak ada kartu/container utama yang mengambang di tengah layar.
    expect(find.byType(Card), findsNothing);

    // Area formulir menempel langsung di bawah header (tanpa celah kartu) dan
    // memenuhi lebar layar.
    final scroll = find.byKey(const Key('auth-form-scroll'));
    expect(scroll, findsOneWidget);
    expect(tester.getTopLeft(scroll).dy, headerSize.height);
    expect(tester.getSize(scroll).width, 390);
    // Konten formulir dibatasi lebarnya agar tetap nyaman dibaca.
    expect(
      tester.getSize(find.byKey(const Key('auth-form-content'))).width,
      lessThanOrEqualTo(480),
    );
  });

  testWidgets('Layout web memakai header penuh lebar dan kolom terbatas', (
    tester,
  ) async {
    _setScreen(tester, const Size(1440, 900));
    await tester.pumpWidget(_app(home: const LoginScreen()));
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byKey(const Key('auth-header'))).width, 1440);
    final content = find.byKey(const Key('auth-form-content'));
    final contentWidth = tester.getSize(content).width;
    expect(contentWidth, lessThanOrEqualTo(520));
    // Kolom formulir dipusatkan, bukan menjadi kartu kecil di tengah.
    final left = tester.getTopLeft(content).dx;
    final right = tester.getTopRight(content).dx;
    expect((left - (1440 - right)).abs(), lessThanOrEqualTo(1));
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('Header mengecil saat keyboard terbuka agar formulir lega', (
    tester,
  ) async {
    _setScreen(tester, const Size(390, 844));
    await tester.pumpWidget(_app(home: const LoginScreen()));
    await tester.pumpAndSettle();
    final before = tester.getSize(find.byKey(const Key('auth-header'))).height;

    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    final after = tester.getSize(find.byKey(const Key('auth-header'))).height;
    expect(after, lessThan(before));
    expect(tester.takeException(), isNull);
    // Field password tetap dapat difokuskan tanpa overflow.
    await tester.tap(find.byKey(const Key('login-password-field')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Register memakai header full-screen yang konsisten', (
    tester,
  ) async {
    _setScreen(tester, const Size(412, 915));
    await tester.pumpWidget(_app(home: const RegisterScreen()));
    await tester.pumpAndSettle();

    final header = find.byKey(const Key('auth-header'));
    expect(tester.getSize(header).width, 412);
    expect(
      find.text('Mulai kelola event dan tiket Anda dalam satu platform.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('auth-header-illustration')), findsOneWidget);
    expect(find.byType(Card), findsNothing);
    expect(
      tester.getSize(find.byKey(const Key('auth-form-content'))).width,
      lessThanOrEqualTo(480),
    );
  });
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
