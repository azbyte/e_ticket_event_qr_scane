/// Fixture demo untuk modul paket & langganan Organizer.
///
/// Hanya direferensikan ketika [AppEnvironment.compileDemoFixtures] bernilai
/// `true` agar data contoh tidak terkompilasi ke build rilis produksi.
library;

import '../organizer_plans/organizer_plans_service.dart';

class OrganizerPlanDemoFixtures {
  OrganizerPlanDemoFixtures._();

  static List<OrganizerPlanModel> seedAvailablePlans() =>
      const <OrganizerPlanModel>[
        OrganizerPlanModel(
          id: 'plan-free',
          name: 'Starter (Gratis)',
          badge: 'Dasar',
          description: 'Paket dasar gratis untuk penyelenggara komunitas pemula.',
          price: 0,
          features: <String>[
            'Maksimal 2 event aktif sekaligus',
            'Hingga 100 tiket per event',
          ],
          maxActiveEvents: 2,
          maxTicketsPerEvent: 100,
          maxStaffPerEvent: 2,
          allowExport: false,
          allowCustomBranding: false,
        ),
        OrganizerPlanModel(
          id: 'plan-pro',
          name: 'Professional',
          badge: 'Populer',
          description: 'Paket menengah untuk event profesional.',
          price: 299000,
          features: <String>[
            'Hingga 10 event aktif sekaligus',
            'Hingga 2.000 tiket per event',
            'Laporan lanjutan',
            'Ekspor data peserta',
            'Kustomisasi branding',
            'Analitik dan grafik',
          ],
          maxActiveEvents: 10,
          maxTicketsPerEvent: 2000,
          maxStaffPerEvent: 15,
          allowExport: true,
          allowCustomBranding: true,
          isCurrent: true,
        ),
        OrganizerPlanModel(
          id: 'plan-enterprise',
          name: 'Enterprise Event',
          badge: 'Skala Besar',
          description: 'Paket untuk event skala besar.',
          price: 999000,
          features: <String>[
            'Event aktif tanpa batas',
            'Kuota tiket tanpa batas',
            'Laporan lanjutan',
            'Ekspor data peserta',
            'Kustomisasi branding',
            'Analitik dan grafik',
          ],
          maxActiveEvents: 999,
          maxTicketsPerEvent: 999999,
          maxStaffPerEvent: 999,
          allowExport: true,
          allowCustomBranding: true,
        ),
      ];

  static OrganizerSubscriptionModel seedCurrentSubscription() =>
      OrganizerSubscriptionModel(
        id: 'sub-2026-001',
        organizerId: 'org-001',
        planId: 'plan-pro',
        planName: 'Professional',
        status: 'active',
        startDate: DateTime.now().subtract(const Duration(days: 15)),
        endDate: DateTime.now().add(const Duration(days: 45)),
        autoRenew: true,
      );

  static List<PlanTransactionModel> seedTransactions() =>
      <PlanTransactionModel>[
        PlanTransactionModel(
          id: 'trx-001',
          subscriptionId: 'sub-2026-001',
          invoiceNumber: 'INV-PLAN-2026-001',
          planName: 'Professional',
          amount: 299000,
          paymentMethod: 'Virtual Account (Simulasi)',
          status: 'paid',
          transactionDate: DateTime.now().subtract(const Duration(days: 15)),
          virtualAccountNumber: '8800123456789001',
          vaBank: 'Simulasi Virtual Account',
        ),
        PlanTransactionModel(
          id: 'trx-002',
          subscriptionId: 'sub-2026-000',
          invoiceNumber: 'INV-PLAN-2026-002',
          planName: 'Professional',
          amount: 299000,
          paymentMethod: 'Virtual Account (Simulasi)',
          status: 'paid',
          transactionDate: DateTime.now().subtract(const Duration(days: 45)),
          virtualAccountNumber: '8800123456789002',
          vaBank: 'Simulasi Virtual Account',
        ),
      ];
}
