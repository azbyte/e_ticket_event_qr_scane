import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/widgets/auth_skeleton.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/admin/tabs/admin_tab_controller.dart';
import 'features/events/screens/event_list_screen.dart';
import 'features/organizer/screens/organizer_dashboard_screen.dart';
import 'features/staff/screens/staff_dashboard_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/notification_provider.dart';
import 'routes/app_routes.dart';
import 'app_router.dart';
import 'services/auth/auth_service.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initialThemeMode = ThemeMode.light});

  /// Mode tema yang sudah dibaca dari penyimpanan sebelum aplikasi dijalankan
  /// (lihat `main.dart`). Default Light Mode agar tampilan awal aplikasi sama
  /// dengan desain yang sudah ada.
  final ThemeMode initialThemeMode;

  /// Peta route statis untuk [MaterialApp].
  ///
  /// **Penting:** `WidgetsApp` memeriksa `routes` **sebelum** `onGenerateRoute`.
  /// Setiap route yang didaftarkan di sini dipaksa memakai `MaterialPageRoute`
  /// bawaan, sehingga transisi dari `ThemeData.pageTransitionsTheme`
  /// (`AppPageTransitionsBuilder`: slide 6 % + fade 280 ms) berlaku untuk
  /// **seluruh halaman** — termasuk `bottomNavigationBar`.
  ///
  /// Karena itu route tab Organizer (`/organizer`, `/organizer/scan`,
  /// `/organizer/profile`) **tidak boleh** didaftarkan di sini: ketiganya harus
  /// ditangani [AppRouter] agar memakai `appTabRoute` (tanpa transisi level
  /// halaman, animasi hanya pada isi). Bila salah satu didaftarkan di sini,
  /// background hitam bottom navigation ikut bergeser dan memudar setiap kali
  /// tab tersebut dibuka — gejalanya terlihat seperti "bergetar" saat berpindah
  /// dari Scan QR atau Profil ke Dashboard.
  @visibleForTesting
  static Map<String, WidgetBuilder> buildStaticRoutes() =>
      <String, WidgetBuilder>{
        AppRoutes.initial: (_) => const AuthGate(),
        // `/login` dan `/register` sengaja tidak didaftarkan di sini agar
        // ditangani [AppRouter]: guard sesi aktif dan transisi autentikasi
        // (fade) tetap berlaku konsisten.
        AppRoutes.adminDashboard: (_) => const RoleGuard(admin: true),
      };

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(AuthService())..restoreSession(),
      ),
      ChangeNotifierProvider<NotificationProvider>(
        create: (_) => NotificationProvider(),
      ),
      // Satu sumber state tema: palet aktif, mode tersimpan, dan pembangunan
      // ulang tree saat tema diganti.
      ChangeNotifierProvider<ThemeProvider>(
        create: (_) => ThemeProvider(initialMode: initialThemeMode),
      ),
    ],
    child: Consumer<ThemeProvider>(
      builder: (context, _, _) => MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        // `theme` selalu berisi tema untuk palet aktif (Light/Dark), sehingga
        // ColorScheme, brightness, dan komponen framework sejalan dengan token
        // warna yang dipakai widget. `darkTheme`/`themeMode` bawaan tidak
        // dipakai agar aplikasi tidak pernah memakai dua palet sekaligus.
        theme: AppTheme.theme,
        // Perpindahan warna terjadi serentak bersama token, tanpa animasi
        // setengah jadi antara palet lama dan baru.
        themeAnimationDuration: Duration.zero,
        // Sengaja tidak memakai `initialRoute: '/'`: nilai itu memaksa route
        // awal selalu `/` sehingga deep link `/e/{eventId}` (tautan
        // pendaftaran publik) dan `/invite/{token}` diabaikan browser.
        // Tanpa `initialRoute`, MaterialApp memakai `defaultRouteName` dari
        // platform (path URL di web) lalu meneruskannya ke [AppRouter].
        onGenerateInitialRoutes: (String initialRouteName) => <Route<dynamic>>[
          AppRouter.generateRoute(RouteSettings(name: initialRouteName)),
        ],
        routes: buildStaticRoutes(),
        onGenerateRoute: AppRouter.generateRoute,
      ),
    ),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) => Consumer<AuthProvider>(
    builder: (context, auth, _) {
      // Layar loading hanya untuk pemulihan sesi awal. Selama percobaan
      // login, LoginScreen tetap terpasang agar isian dan pesan error
      // (mis. "Password salah.") tidak hilang.
      if (auth.isRestoringSession) return const _LoadingScreen();
      if (!auth.isAuthenticated) return const LoginScreen();
      return _homeForRole(auth.user!.role.name);
    },
  );
}

class RoleGuard extends StatelessWidget {
  const RoleGuard({super.key, required this.admin});
  final bool admin;

  @override
  Widget build(BuildContext context) => Consumer<AuthProvider>(
    builder: (context, auth, _) {
      if (auth.isRestoringSession) return const _LoadingScreen();
      if (!auth.isAuthenticated) return const LoginScreen();
      final role = auth.user!.role.name;
      if (role != (admin ? 'admin' : 'organizer')) {
        return _homeForRole(role);
      }
      return admin
          ? const AdminTabController()
          : const OrganizerDashboardScreen();
    },
  );
}

Widget _homeForRole(String role) => role == 'admin'
    ? const RoleGuard(admin: true)
    : role == 'organizer'
    ? const RoleGuard(admin: false)
    : role == 'staff'
    ? const StaffDashboardScreen()
    : role == 'attendee'
    ? const EventListScreen()
    : const LoginScreen();

/// Layar tunggu saat sesi pengguna sedang dipulihkan.
///
/// Memakai **kerangka halaman login** (`LoginSkeleton`), bukan spinner dan
/// bukan tata letak tersendiri: begitu sesi selesai dipulihkan, pengguna yang
/// belum masuk langsung melihat `LoginScreen` pada posisi, ukuran, dan
/// komposisi yang persis sama — tanpa pergeseran tata letak. Kesamaan geometri
/// kedua state diuji di
/// `test/features/auth/login_skeleton_geometry_test.dart`.
///
/// Catatan: bila sesi ternyata valid, layar ini singkat diikuti dashboard
/// (sama seperti layar tunggu sebelumnya). Fase ini hanya berlangsung selama
/// pembacaan sesi lokal.
class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) => const LoginSkeleton();
}
