/// Regresi alur pendaftaran publik: konfirmasi nama + email sebelum pesanan
/// dibuat, dan pengalihan otomatis setelah pembayaran berhasil.
library;

import 'package:e_ticket_event_qr_scane/core/constants/app_constants.dart';
import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:e_ticket_event_qr_scane/features/payments/screens/payment_screen.dart';
import 'package:e_ticket_event_qr_scane/features/payments/screens/payment_status_screen.dart';
import 'package:e_ticket_event_qr_scane/features/public_event/screens/public_registration_screen.dart';
import 'package:e_ticket_event_qr_scane/models/event/attendee_field_definition.dart';
import 'package:e_ticket_event_qr_scane/models/event/event_model.dart';
import 'package:e_ticket_event_qr_scane/models/event/ticket_type_model.dart';
import 'package:e_ticket_event_qr_scane/models/payment/email_delivery_model.dart';
import 'package:e_ticket_event_qr_scane/models/payment/payment_model.dart';
import 'package:e_ticket_event_qr_scane/providers/order_provider.dart';
import 'package:e_ticket_event_qr_scane/providers/payment_provider.dart';
import 'package:e_ticket_event_qr_scane/routes/app_routes.dart';
import 'package:e_ticket_event_qr_scane/services/order/order_service.dart';
import 'package:e_ticket_event_qr_scane/services/payment/payment_service.dart';
import 'package:e_ticket_event_qr_scane/services/public_event/public_event_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Service event publik palsu (tanpa HTTP).
class _FakePublicEventService extends PublicEventService {
  _FakePublicEventService(this.data);

  final PublicEventData data;

  @override
  Future<PublicEventData> loadEvent(String eventId) async => data;
}

/// Service pesanan palsu: mencatat payload yang dikirim UI.
class _FakeOrderService extends OrderService {
  _FakeOrderService({
    this.status = AppConstants.orderStatusPendingPayment,
    this.grandTotal = 50000,
  });

  final String status;
  final double grandTotal;

  int createCalls = 0;
  Map<String, dynamic>? lastPayload;

  @override
  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> payload) async {
    createCalls += 1;
    lastPayload = payload;
    return <String, dynamic>{
      'id': 'order-1',
      'event_id': payload['event_id'],
      'event_title': 'Konser Musik',
      'status': status,
      'total_amount': grandTotal,
      'grand_total': grandTotal,
      'items': const <dynamic>[],
      'email_delivery': <String, dynamic>{
        'configured': true,
        'transport': 'smtp',
        'delivered': true,
        'queued': false,
        'status': 'SENT',
        'results': <dynamic>[
          <String, dynamic>{
            'ticket_id': 'ticket-1',
            'recipient': payload['attendee_email'],
            'status': 'SENT',
          },
        ],
      },
    };
  }
}

/// Service pembayaran palsu: mengembalikan pembayaran pending tanpa HTTP.
class _FakePaymentService extends PaymentService {
  @override
  Future<Map<String, dynamic>> getPayment(String orderId) async =>
      <String, dynamic>{
        'id': 'pay-1',
        'order_id': orderId,
        'method': 'virtual_account',
        'status': AppConstants.paymentStatusPending,
        'amount': 1250000,
        'virtual_account_number': '8808123456789012',
        'va_bank': 'Bank Simulasi',
        'expired_at': DateTime.now()
            .add(const Duration(hours: 24))
            .toIso8601String(),
      };
}

EventModel _event({
  List<AttendeeFieldDefinition> attendeeFieldDefinitions =
      const <AttendeeFieldDefinition>[],
}) => EventModel(
  id: 'evt-1',
  organizerId: 'org-1',
  title: 'Konser Musik',
  startDateTime: DateTime(2026, 12, 5, 19),
  endDateTime: DateTime(2026, 12, 5, 22),
  eventType: 'offline',
  location: 'Padang',
  status: 'published',
  isPublic: true,
  attendeeFieldDefinitions: attendeeFieldDefinitions,
);

TicketTypeModel _ticket({double price = 50000}) => TicketTypeModel(
  id: 'tt-1',
  eventId: 'evt-1',
  name: 'Reguler',
  price: price,
  quota: 20,
);

PublicEventData _data({
  double price = 50000,
  List<AttendeeFieldDefinition> attendeeFieldDefinitions =
      const <AttendeeFieldDefinition>[],
}) => PublicEventData(
  event: _event(attendeeFieldDefinitions: attendeeFieldDefinitions),
  ticketTypes: <TicketTypeModel>[_ticket(price: price)],
);

/// Merekam nama route yang dibuka (untuk memeriksa pengalihan otomatis).
class _RouteLog extends NavigatorObserver {
  final List<String?> pushed = <String?>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route.settings.name);
    super.didPush(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    pushed.add(newRoute?.settings.name);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }
}

Future<_RouteLog> _pumpApp(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final log = _RouteLog();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      navigatorObservers: <NavigatorObserver>[log],
      home: home,
      onGenerateRoute: (settings) => MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => const Scaffold(body: Text('Halaman Event')),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return log;
}

/// Mengisi formulir lalu membuka halaman konfirmasi.
Future<void> _fillAndSubmit(
  WidgetTester tester, {
  Map<String, String> customAnswers = const <String, String>{},
}) async {
  // Layar kecil membuat sebagian isian berada di luar viewport; gulirkan dulu
  // agar dapat diketuk seperti interaksi pengguna sebenarnya.
  Future<void> reveal(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
  }

  final ticket = find.byKey(const Key('public-registration-ticket-tt-1'));
  await reveal(ticket);
  await tester.tap(ticket);
  await tester.pump();

  final name = find.byKey(const Key('public-registration-field-name'));
  await reveal(name);
  await tester.enterText(name, 'Budi Santoso');

  final email = find.byKey(const Key('public-registration-field-email'));
  await reveal(email);
  await tester.enterText(email, 'budi@example.com');
  for (final entry in customAnswers.entries) {
    final field = find.byKey(Key('public-registration-field-${entry.key}'));
    await reveal(field);
    await tester.enterText(field, entry.value);
  }
  await tester.pump();

  final submit = find.byKey(const Key('public-registration-submit'));
  await reveal(submit);
  await tester.tap(submit);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  group('Konfirmasi data peserta', () {
    testWidgets('formulir menampilkan halaman konfirmasi nama & email', (
      tester,
    ) async {
      final orders = _FakeOrderService();
      await _pumpApp(
        tester,
        PublicRegistrationScreen(
          eventId: 'evt-1',
          service: _FakePublicEventService(_data()),
          orderProvider: OrderProvider(orders),
        ),
      );
      await _fillAndSubmit(tester);

      // Halaman konfirmasi tampil dengan nama + email yang diketik.
      expect(find.text('Konfirmasi Data'), findsOneWidget);
      expect(
        find.text('Apakah nama dan email ini sudah benar?'),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('public-confirm-name'))).data,
        'Budi Santoso',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('public-confirm-email'))).data,
        'budi@example.com',
      );

      // Belum ada pesanan yang dibuat sebelum peserta mengonfirmasi.
      expect(orders.createCalls, 0);
    });

    testWidgets('kembali memperbaiki data tanpa membuat pesanan', (
      tester,
    ) async {
      final orders = _FakeOrderService();
      await _pumpApp(
        tester,
        PublicRegistrationScreen(
          eventId: 'evt-1',
          service: _FakePublicEventService(_data()),
          orderProvider: OrderProvider(orders),
        ),
      );
      await _fillAndSubmit(tester);
      expect(find.text('Konfirmasi Data'), findsOneWidget);

      await tester.tap(find.byKey(const Key('public-confirm-edit')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Kembali ke formulir dengan isian tetap utuh, tanpa pesanan baru.
      expect(find.text('Konfirmasi Data'), findsNothing);
      expect(
        find.byKey(const Key('public-registration-submit')),
        findsOneWidget,
      );
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('budi@example.com'), findsOneWidget);
      expect(orders.createCalls, 0);
    });

    testWidgets('melanjutkan membuat pesanan dengan email terkonfirmasi', (
      tester,
    ) async {
      final orders = _FakeOrderService(
        status: AppConstants.orderStatusPaid,
        grandTotal: 0,
      );
      await _pumpApp(
        tester,
        PublicRegistrationScreen(
          eventId: 'evt-1',
          service: _FakePublicEventService(_data(price: 0)),
          orderProvider: OrderProvider(orders),
        ),
      );
      await _fillAndSubmit(tester);
      await tester.tap(find.byKey(const Key('public-confirm-continue')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(orders.createCalls, 1);
      final attendees = (orders.lastPayload!['attendees'] as List).first as Map;
      expect(attendees['name'], 'Budi Santoso');
      expect(attendees['email'], 'budi@example.com');
      expect(orders.lastPayload!['attendee_email'], 'budi@example.com');
    });

    testWidgets('mengirim jawaban field kustom saat membuat pesanan', (
      tester,
    ) async {
      final orders = _FakeOrderService(
        status: AppConstants.orderStatusPaid,
        grandTotal: 0,
      );
      await _pumpApp(
        tester,
        PublicRegistrationScreen(
          eventId: 'evt-1',
          service: _FakePublicEventService(
            _data(
              price: 0,
              attendeeFieldDefinitions: const <AttendeeFieldDefinition>[
                AttendeeFieldDefinition(
                  key: 'name',
                  label: 'Nama lengkap',
                  required: true,
                ),
                AttendeeFieldDefinition(
                  key: 'email',
                  label: 'Email',
                  required: true,
                ),
                AttendeeFieldDefinition(
                  key: 'nim',
                  label: 'NIM',
                  required: true,
                ),
                AttendeeFieldDefinition(
                  key: 'organization',
                  label: 'Instansi',
                  required: false,
                ),
              ],
            ),
          ),
          orderProvider: OrderProvider(orders),
        ),
      );
      await _fillAndSubmit(
        tester,
        customAnswers: const <String, String>{
          'nim': '12345',
          'organization': 'Kampus A',
        },
      );
      await tester.tap(find.byKey(const Key('public-confirm-continue')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final attendees = (orders.lastPayload!['attendees'] as List).first as Map;
      expect(attendees['custom_fields'], {
        'nim': '12345',
        'organization': 'Kampus A',
      });
    });

    testWidgets(
      'pendaftaran dan konfirmasi data menampilkan biaya admin 10% serta total Virtual Account',
      (tester) async {
        expect(AppConstants.serviceFeeForSubtotal(10000), 1000);
        expect(AppConstants.grandTotalForSubtotal(10000), 11000);
        expect(AppConstants.serviceFeeForSubtotal(50000), 5000);
        expect(AppConstants.grandTotalForSubtotal(50000), 55000);

        final orders = _FakeOrderService();
        await _pumpApp(
          tester,
          PublicRegistrationScreen(
            eventId: 'evt-1',
            service: _FakePublicEventService(_data(price: 10000)),
            orderProvider: OrderProvider(orders),
          ),
        );

        final ticket = find.byKey(const Key('public-registration-ticket-tt-1'));
        await tester.ensureVisible(ticket);
        await tester.tap(ticket);
        await tester.pump();

        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-registration-service-fee')))
              .data,
          'Rp 1.000',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-registration-grand-total')))
              .data,
          'Rp 11.000',
        );

        await _fillAndSubmit(tester);

        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-confirm-service-fee')))
              .data,
          'Rp 1.000',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-confirm-grand-total')))
              .data,
          'Rp 11.000',
        );
      },
    );

    testWidgets(
      'pendaftaran dan konfirmasi tiket gratis tidak menambah biaya admin',
      (tester) async {
        expect(AppConstants.serviceFeeForSubtotal(0), 0);
        expect(AppConstants.grandTotalForSubtotal(0), 0);

        final orders = _FakeOrderService(
          status: AppConstants.orderStatusPaid,
          grandTotal: 0,
        );
        await _pumpApp(
          tester,
          PublicRegistrationScreen(
            eventId: 'evt-1',
            service: _FakePublicEventService(_data(price: 0)),
            orderProvider: OrderProvider(orders),
          ),
        );

        final ticket = find.byKey(const Key('public-registration-ticket-tt-1'));
        await tester.ensureVisible(ticket);
        await tester.tap(ticket);
        await tester.pump();

        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-registration-service-fee')))
              .data,
          'Gratis',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-registration-grand-total')))
              .data,
          'Gratis',
        );

        await _fillAndSubmit(tester);

        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-confirm-service-fee')))
              .data,
          'Gratis',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const Key('public-confirm-grand-total')))
              .data,
          'Gratis',
        );
      },
    );
  });

  group('Pemberitahuan setelah pembayaran berhasil', () {
    PaymentModel paidPayment() => PaymentModel(
      id: 'pay-1',
      orderId: 'order-1',
      method: 'virtual_account',
      status: AppConstants.paymentStatusPaid,
      amount: 55000,
      virtualAccountNumber: '8808123456789012',
      vaBank: 'Bank Simulasi',
    );

    testWidgets('tidak menawarkan halaman tiket dan mengarahkan otomatis', (
      tester,
    ) async {
      final log = await _pumpApp(
        tester,
        PaymentStatusScreen(
          orderId: 'order-1',
          eventId: 'evt-1',
          isSuccess: true,
          payment: paidPayment(),
          redirectDelay: const Duration(seconds: 2),
          emailDelivery: EmailDeliverySummary.fromJson(<String, dynamic>{
            'configured': true,
            'transport': 'smtp',
            'delivered': true,
            'status': 'SENT',
            'results': <dynamic>[
              <String, dynamic>{
                'ticket_id': 'ticket-1',
                'recipient': 'budi@example.com',
                'status': 'SENT',
              },
            ],
          }),
        ),
      );

      // Pemberitahuan pembayaran berhasil + status email.
      expect(find.text('Pembayaran Berhasil!'), findsOneWidget);
      expect(find.byKey(const Key('payment-email-status')), findsOneWidget);
      // Peserta tidak ditawari membuka halaman tiket.
      expect(find.textContaining('E-Ticket Saya'), findsNothing);
      expect(find.textContaining('Buka E-Ticket'), findsNothing);
      expect(find.byKey(const Key('payment-status-redirect')), findsOneWidget);

      // Setelah hitung mundur, kembali ke halaman pendaftaran event.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 400));

      expect(log.pushed, contains(AppRoutes.publicEventPath('evt-1')));
      expect(find.text('Halaman Event'), findsOneWidget);
    });

    testWidgets('pendaftaran gratis memakai judul pendaftaran berhasil', (
      tester,
    ) async {
      await _pumpApp(
        tester,
        PaymentStatusScreen(
          orderId: 'order-1',
          eventId: 'evt-1',
          isSuccess: true,
          redirectDelay: const Duration(seconds: 30),
        ),
      );
      expect(find.text('Pendaftaran Berhasil!'), findsOneWidget);
      // Tidak ada baris pembayaran karena tidak ada transaksi.
      expect(find.text('Metode Pembayaran'), findsNothing);
    });

    testWidgets('pembayaran gagal tetap menawarkan coba lagi', (tester) async {
      await _pumpApp(
        tester,
        PaymentStatusScreen(
          orderId: 'order-1',
          eventId: 'evt-1',
          isSuccess: false,
          payment: PaymentModel(
            id: 'pay-1',
            orderId: 'order-1',
            method: 'virtual_account',
            status: AppConstants.paymentStatusFailed,
            amount: 55000,
          ),
        ),
      );
      expect(find.text('Pembayaran Gagal'), findsOneWidget);
      expect(
        find.byKey(const Key('payment-status-retry-button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('payment-status-redirect')), findsNothing);
    });
  });

  group('Responsivitas alur pendaftaran', () {
    const sizes = <Size>[
      Size(320, 640), // ponsel kecil
      Size(390, 844), // ponsel umum
      Size(768, 1024), // tablet
      Size(1440, 900), // desktop
    ];

    for (final size in sizes) {
      testWidgets('formulir & konfirmasi tanpa overflow pada $size', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          PublicRegistrationScreen(
            eventId: 'evt-1',
            service: _FakePublicEventService(_data()),
            orderProvider: OrderProvider(_FakeOrderService()),
          ),
          size: size,
        );
        expect(tester.takeException(), isNull);

        await _fillAndSubmit(tester);
        expect(find.text('Konfirmasi Data'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('pemberitahuan pembayaran tanpa overflow pada $size', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          PaymentStatusScreen(
            orderId: 'order-1',
            eventId: 'evt-1',
            isSuccess: true,
            redirectDelay: const Duration(seconds: 30),
            payment: PaymentModel(
              id: 'pay-1',
              orderId: 'order-1',
              method: 'virtual_account',
              status: AppConstants.paymentStatusPaid,
              amount: 1250000,
              virtualAccountNumber: '8808123456789012',
              vaBank: 'Bank Simulasi',
            ),
            emailDelivery: EmailDeliverySummary.fromJson(<String, dynamic>{
              'configured': true,
              'delivered': true,
              'status': 'SENT',
              'results': <dynamic>[
                <String, dynamic>{
                  'ticket_id': 'ticket-1',
                  'recipient': 'budi@example.com',
                  'status': 'SENT',
                },
              ],
            }),
          ),
          size: size,
        );
        expect(find.text('Pembayaran Berhasil!'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('halaman pembayaran tanpa overflow pada $size', (
        tester,
      ) async {
        await _pumpApp(
          tester,
          PaymentScreen(
            orderId: 'order-1',
            eventId: 'evt-1',
            paymentProvider: PaymentProvider(_FakePaymentService()),
          ),
          size: size,
        );
        // Muat data pembayaran (fake) lalu periksa tata letaknya.
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.textContaining('8808123456789012'), findsOneWidget);
        expect(find.text('Simulasikan Pembayaran Berhasil'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
