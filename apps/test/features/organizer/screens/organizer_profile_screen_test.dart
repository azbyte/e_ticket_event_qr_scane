import 'package:e_ticket_event_qr_scane/core/errors/app_exception.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/core/theme/theme_provider.dart';
import 'package:e_ticket_event_qr_scane/features/organizer/screens/organizer_profile_screen.dart';
import 'package:e_ticket_event_qr_scane/providers/auth_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/auth/auth_service.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_plans/organizer_plans_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> me() async => <String, dynamic>{
    'id': 'org-1',
    'name': 'Rodrigo Diaz',
    'email': 'elcid@gmail.com',
    'username': 'elcid',
    'role': 'organizer',
  };

  @override
  Future<void> logout() async {}
}

class _FakeOrganizerPlansService extends OrganizerPlansService {
  _FakeOrganizerPlansService({
    this.subscription,
    this.errorToThrow,
  }) : super.forTesting();

  OrganizerSubscriptionModel? subscription;
  Object? errorToThrow;
  int fetchCount = 0;

  @override
  Future<OrganizerSubscriptionModel?> getCurrentSubscription() async {
    fetchCount++;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return subscription;
  }
}

Widget _wrapProfile({
  required OrganizerPlansService plansService,
  Map<String, WidgetBuilder> routes = const <String, WidgetBuilder>{},
  double textScale = 1.0,
  Key? screenKey,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(_FakeAuthService())..restoreSession(),
      ),
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      routes: routes,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: OrganizerProfileScreen(
        key: screenKey,
        plansService: plansService,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'menampilkan status berlangganan dan nama paket saat organizer memiliki langganan aktif',
    (tester) async {
      final service = _FakeOrganizerPlansService(
        subscription: OrganizerSubscriptionModel(
          id: 'sub-pro-1',
          organizerId: 'org-1',
          planId: 'plan-pro',
          planName: 'Professional',
          status: 'active',
          startDate: DateTime(2026, 12, 17),
          endDate: DateTime(2027, 1, 17),
          autoRenew: true,
        ),
      );

      await tester.pumpWidget(_wrapProfile(plansService: service));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile-subscription-badge')), findsOneWidget);
      expect(find.text('Berlangganan · Professional'), findsOneWidget);

      final tile = find.byKey(const Key('profile-subscription-status-tile'));
      expect(tile, findsOneWidget);
      expect(
        find.descendant(of: tile, matching: find.text('Status Langganan')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text('Berlangganan')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.text('Paket Professional • Aktif hingga 17 Jan 2027'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'menampilkan status Belum Berlangganan saat organizer tidak memiliki langganan aktif',
    (tester) async {
      final service = _FakeOrganizerPlansService(subscription: null);

      await tester.pumpWidget(_wrapProfile(plansService: service));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile-subscription-badge')), findsOneWidget);
      expect(find.text('Belum Berlangganan'), findsNWidgets(2));
      expect(find.text('Belum berlangganan paket apa pun'), findsOneWidget);
    },
  );

  testWidgets(
    'menampilkan status Menunggu Bayar dan Ditangguhkan beserta nama paketnya',
    (tester) async {
      final pendingService = _FakeOrganizerPlansService(
        subscription: OrganizerSubscriptionModel(
          id: 'sub-pending',
          organizerId: 'org-1',
          planId: 'plan-pro',
          planName: 'Professional',
          status: 'pending_payment',
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2027, 1, 1),
        ),
      );

      await tester.pumpWidget(_wrapProfile(plansService: pendingService));
      await tester.pumpAndSettle();

      expect(find.text('Menunggu Bayar · Professional'), findsOneWidget);
      expect(
        find.text('Paket Professional • Menunggu pembayaran'),
        findsOneWidget,
      );

      final suspendedService = _FakeOrganizerPlansService(
        subscription: OrganizerSubscriptionModel(
          id: 'sub-susp',
          organizerId: 'org-1',
          planId: 'plan-ent',
          planName: 'Enterprise Event',
          status: 'suspended',
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2027, 1, 1),
        ),
      );

      await tester.pumpWidget(
        _wrapProfile(
          plansService: suspendedService,
          screenKey: const ValueKey<String>('suspended'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ditangguhkan · Enterprise Event'), findsOneWidget);
      expect(
        find.text('Paket Enterprise Event • Langganan ditangguhkan'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'menampilkan error dan tombol muat ulang saat gagal mengambil status langganan',
    (tester) async {
      final service = _FakeOrganizerPlansService(
        errorToThrow: const NetworkException('Koneksi terputus'),
      );

      await tester.pumpWidget(_wrapProfile(plansService: service));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile-subscription-badge')), findsNothing);
      expect(
        find.text('Gagal memuat status: Koneksi terputus'),
        findsOneWidget,
      );

      service.errorToThrow = null;
      service.subscription = OrganizerSubscriptionModel(
        id: 'sub-ent-1',
        organizerId: 'org-1',
        planId: 'plan-ent',
        planName: 'Enterprise Event',
        status: 'active',
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2027, 1, 1),
      );

      final retryFinder = find.byKey(const Key('profile-subscription-retry'));
      await tester.ensureVisible(retryFinder);
      await tester.pumpAndSettle();
      await tester.tap(retryFinder);
      await tester.pumpAndSettle();

      expect(service.fetchCount, 2);
      expect(
        find.text('Paket Enterprise Event • Aktif hingga 1 Jan 2027'),
        findsOneWidget,
      );
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.text('Berlangganan · Enterprise Event'), findsOneWidget);
    },
  );

  testWidgets(
    'memperbarui status langganan otomatis saat kembali dari halaman Paket & Langganan',
    (tester) async {
      final service = _FakeOrganizerPlansService(subscription: null);

      await tester.pumpWidget(
        _wrapProfile(
          plansService: service,
          routes: <String, WidgetBuilder>{
            AppRoutes.organizerPlans: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    service.subscription = OrganizerSubscriptionModel(
                      id: 'sub-pro-new',
                      organizerId: 'org-1',
                      planId: 'plan-pro',
                      planName: 'Professional',
                      status: 'active',
                      startDate: DateTime(2026, 12, 3),
                      endDate: DateTime(2027, 1, 3),
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('Selesai Upgrade'),
                ),
              ),
            ),
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Belum berlangganan paket apa pun'), findsOneWidget);

      final tileFinder =
          find.byKey(const Key('profile-subscription-status-tile'));
      await tester.ensureVisible(tileFinder);
      await tester.pumpAndSettle();
      await tester.tap(tileFinder);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Selesai Upgrade'));
      await tester.pumpAndSettle();

      expect(service.fetchCount, 2);
      expect(
        find.text('Paket Professional • Aktif hingga 3 Jan 2027'),
        findsOneWidget,
      );
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.text('Berlangganan · Professional'), findsOneWidget);
    },
  );

  testWidgets(
    'tata letak profil dan badge paket panjang tetap aman tanpa overflow pada layar sempit dan lebar',
    (tester) async {
      const sizes = <Size>[Size(320, 568), Size(1280, 800)];

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final service = _FakeOrganizerPlansService(
          subscription: OrganizerSubscriptionModel(
            id: 'sub-long',
            organizerId: 'org-1',
            planId: 'plan-ent',
            planName: 'Enterprise Event Nusantara Unlimited Edition',
            status: 'active',
            startDate: DateTime(2026, 12, 3),
            endDate: DateTime(2027, 12, 3),
          ),
        );

        await tester.pumpWidget(
          _wrapProfile(
            plansService: service,
            textScale: size.width <= 320 ? 1.3 : 1.0,
            screenKey: ValueKey<Size>(size),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'Layout $size');
        expect(
          find.textContaining('Enterprise Event Nusantara Unlimited Edition'),
          findsWidgets,
        );
      }
    },
  );
}
