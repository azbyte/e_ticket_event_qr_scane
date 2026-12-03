/// Verifikasi bahwa skeleton login menempati **kotak yang sama** dengan
/// halaman login sebenarnya.
///
/// Skeleton bukan tata letak baru: keduanya memakai `AuthShell` yang sama
/// (lihat `AuthShell.skeleton`). Pengujian ini membandingkan geometri komponen
/// kunci pada beberapa ukuran layar dan menuntut posisi/ukuran yang identik,
/// sehingga tidak ada pergeseran tata letak saat halaman asli tampil.
///
/// Sebagai penjaga regresi, geometri halaman login **asli** juga dibandingkan
/// dengan hasil pengukuran sebelum skeleton ditambahkan: refactor `AuthShell`
/// tidak boleh menggeser halaman login sedikit pun.
library;

import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/auth/screens/login_screen.dart';
import 'package:e_ticket_event_qr_scane/features/auth/widgets/auth_skeleton.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Service palsu: skeleton maupun halaman login tidak memanggil jaringan.
class _FakeAuthService extends AuthService {}

/// Ukuran layar yang diuji: ponsel kecil, ponsel umum, tablet, dan desktop.
const List<Size> _sizes = <Size>[
  Size(320, 640),
  Size(390, 844),
  Size(768, 1024),
  Size(1440, 900),
];

/// Geometri halaman login asli **sebelum** skeleton ditambahkan.
///
/// Diambil dari pengukuran langsung (bukan perkiraan) dan dipakai sebagai
/// penjaga regresi: nilai ini harus tetap sama setelah refactor. Nama kunci
/// sama dengan `Key` komponennya.
final Map<Size, Map<String, Rect>> _baselines = <Size, Map<String, Rect>>{
  Size(320, 640): <String, Rect>{
    'auth-header': Rect.fromLTWH(0, 0, 320, 192),
    'auth-form-content': Rect.fromLTWH(16, 212, 288, 439),
    'login-identity-field': Rect.fromLTWH(16, 350, 288, 53),
    'login-password-field': Rect.fromLTWH(16, 417, 288, 53),
    'login-forgot-password-link': Rect.fromLTWH(128.2, 474, 175.8, 40),
    'login-submit-button': Rect.fromLTWH(16, 532, 288, 54),
  },
  Size(390, 844): <String, Rect>{
    'auth-header': Rect.fromLTWH(0, 0, 390, 287),
    'auth-form-content': Rect.fromLTWH(20, 315, 350, 469),
    'login-identity-field': Rect.fromLTWH(20, 473, 350, 55),
    'login-password-field': Rect.fromLTWH(20, 542, 350, 55),
    'login-forgot-password-link': Rect.fromLTWH(176, 601, 194, 40),
    'login-submit-button': Rect.fromLTWH(20, 659, 350, 54),
  },
  Size(1440, 900): <String, Rect>{
    'auth-header': Rect.fromLTWH(0, 0, 1440, 342),
    'auth-form-content': Rect.fromLTWH(460, 370, 520, 437),
    'login-identity-field': Rect.fromLTWH(460, 487, 520, 58),
    'login-password-field': Rect.fromLTWH(460, 559, 520, 58),
    'login-forgot-password-link': Rect.fromLTWH(758.7, 621, 221.3, 40),
    'login-submit-button': Rect.fromLTWH(460, 679, 520, 54),
  },
};

/// Key komponen yang harus menempati kotak identik pada kedua state.
const List<Key> _anchors = <Key>[
  Key('auth-header'),
  Key('auth-form-scroll'),
  Key('auth-form-content'),
  Key('login-identity-field'),
  Key('login-password-field'),
  Key('login-forgot-password-link'),
  Key('login-submit-button'),
];

Future<void> _pump(WidgetTester tester, Widget home, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ChangeNotifierProvider<AuthProvider>(
      create: (_) => AuthProvider(_FakeAuthService()),
      child: MaterialApp(theme: AppTheme.lightTheme, home: home),
    ),
  );
  // Animasi masuk `_AuthEntrance` (320 ms) menggeser konten 14 px; tunggu
  // selesai agar pembandingan memakai posisi akhir. Skeleton memakai shimmer
  // berulang sehingga `pumpAndSettle` tidak boleh dipakai.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Mengumpulkan rect semua anchor; gagal bila ada yang tidak ditemukan.
Map<Key, Rect> _rects(WidgetTester tester) {
  final Map<Key, Rect> result = <Key, Rect>{};
  for (final key in _anchors) {
    final Finder finder = find.byKey(key);
    expect(
      finder,
      findsOneWidget,
      reason: 'Komponen $key harus ada pada kedua state',
    );
    result[key] = tester.getRect(finder);
  }
  return result;
}

/// Membandingkan dua rect dengan toleransi sub-piksel.
void _expectRect(Rect actual, Rect expected, String label) {
  expect(
    actual.left,
    moreOrLessEquals(expected.left, epsilon: 0.05),
    reason: '$label: left ${actual.left} != ${expected.left}',
  );
  expect(
    actual.top,
    moreOrLessEquals(expected.top, epsilon: 0.05),
    reason: '$label: top ${actual.top} != ${expected.top}',
  );
  expect(
    actual.width,
    moreOrLessEquals(expected.width, epsilon: 0.05),
    reason: '$label: width ${actual.width} != ${expected.width}',
  );
  expect(
    actual.height,
    moreOrLessEquals(expected.height, epsilon: 0.05),
    reason: '$label: height ${actual.height} != ${expected.height}',
  );
}

void main() {
  for (final size in _sizes) {
    group('Login skeleton identik dengan login asli pada $size', () {
      testWidgets('posisi & ukuran setiap komponen sama persis', (
        tester,
      ) async {
        await _pump(tester, const LoginSkeleton(), size);
        final Map<Key, Rect> skeleton = _rects(tester);

        await _pump(tester, const LoginScreen(), size);
        final Map<Key, Rect> real = _rects(tester);

        for (final key in _anchors) {
          _expectRect(skeleton[key]!, real[key]!, '$key skeleton vs login');
        }
      });

      testWidgets('tinggi kolom formulir (termasuk footer) sama', (
        tester,
      ) async {
        await _pump(tester, const LoginSkeleton(), size);
        final double skeletonHeight = tester
            .getRect(find.byKey(const Key('auth-form-content')))
            .height;

        await _pump(tester, const LoginScreen(), size);
        final double realHeight = tester
            .getRect(find.byKey(const Key('auth-form-content')))
            .height;

        // Tinggi kolom = judul + keterangan + jarak + formulir + jarak +
        // footer, sehingga kesamaan nilai ini membuktikan seluruh blok teks
        // dan tautan bawah menempati ruang yang sama.
        expect(skeletonHeight, moreOrLessEquals(realHeight, epsilon: 0.01));
      });

      final baseline = _baselines[size];
      if (baseline != null) {
        testWidgets('halaman login asli tidak bergeser dari baseline', (
          tester,
        ) async {
          await _pump(tester, const LoginScreen(), size);
          final Map<Key, Rect> real = _rects(tester);

          for (final entry in baseline.entries) {
            _expectRect(
              real[Key(entry.key)]!,
              entry.value,
              '${entry.key} login vs baseline',
            );
          }
        });
      }
    });
  }

  testWidgets('skeleton tidak memakai spinner', (tester) async {
    await _pump(tester, const LoginSkeleton(), const Size(390, 844));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
