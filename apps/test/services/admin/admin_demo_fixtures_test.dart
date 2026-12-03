import 'package:e_ticket_event_qr_scane/core/config/app_environment.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_audit_log_service.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_package_service.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_revenue_service.dart';
import 'package:e_ticket_event_qr_scane/services/admin/admin_subscription_service.dart';
import 'package:e_ticket_event_qr_scane/services/mock/admin_demo_fixtures.dart';
import 'package:e_ticket_event_qr_scane/services/mock/organizer_plan_demo_fixtures.dart';
import 'package:e_ticket_event_qr_scane/services/organizer_plans/organizer_plans_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'AppEnvironment.compileDemoFixtures aktif pada non-release dan fixture demo terisi lengkap',
    () {
      expect(AppEnvironment.compileDemoFixtures, equals(!kReleaseMode));
      expect(AdminDemoFixtures.seedPackages(), hasLength(4));
      expect(AdminDemoFixtures.seedSubscriptions(), hasLength(5));
      expect(AdminDemoFixtures.seedTicketTransactions(), hasLength(5));
      expect(AdminDemoFixtures.seedPackageTransactions(), hasLength(3));
      expect(AdminDemoFixtures.seedAuditLogs(), hasLength(5));
      expect(AdminDemoFixtures.seedAccounts(), hasLength(7));

      expect(OrganizerPlanDemoFixtures.seedAvailablePlans(), hasLength(3));
      expect(
        OrganizerPlanDemoFixtures.seedCurrentSubscription().planId,
        equals('plan-pro'),
      );
      expect(OrganizerPlanDemoFixtures.seedTransactions(), hasLength(2));
    },
  );

  test(
    'service admin dan organizer tetap memuat data fixture di lingkungan test',
    () async {
      final packages = await AdminPackageService.instance.getPackages();
      final subs = await AdminSubscriptionService.instance.getSubscriptions();
      final ticketTx = await AdminRevenueService.instance
          .getTicketTransactions();
      final pkgTx = await AdminRevenueService.instance
          .getPackageTransactions();
      final auditLogs = await AdminAuditLogService.instance.getAuditLogs();
      final orgPlans = await OrganizerPlansService.instance
          .getAvailablePlans();
      final orgSub = await OrganizerPlansService.instance
          .getCurrentSubscription();
      final orgTx = await OrganizerPlansService.instance
          .getTransactionHistory();

      expect(packages, hasLength(4));
      expect(subs, hasLength(5));
      expect(ticketTx, hasLength(5));
      expect(pkgTx, hasLength(3));
      expect(auditLogs, hasLength(5));
      expect(orgPlans, hasLength(3));
      expect(orgSub, isNotNull);
      expect(orgSub!.planId, equals('plan-pro'));
      expect(orgTx, hasLength(2));
    },
  );
}
