/// Organizer shell and dashboard aggregation service (FR-66).
///
/// Dashboard values are derived from the repository selected for the app mode.
library;

import 'package:flutter/foundation.dart';

import '../../models/event/event_model.dart';
import '../organizer_events/organizer_event_contract.dart';
import '../organizer_events/organizer_event_repository.dart';
import '../organizer_events/organizer_event_repository_factory.dart';

class OrganizerDashboardMetrics {
  final int totalEvents;
  final int draftEvents;
  final int pendingReviewEvents;
  final int revisionEvents;
  final int publishedEvents;
  final int totalTicketsSold;
  final int pendingOrders;
  final int totalParticipants;
  final int attendeesCheckedIn;
  final double grossSales;
  final double checkInRate;

  /// Event terbaru untuk kartu Dashboard (maksimal yang dikirim backend).
  final List<Map<String, dynamic>> recentEvents;

  /// Seluruh event milik Organizer dalam bentuk ringkas.
  ///
  /// Dipakai pencarian nama event pada Dashboard. Berbeda dari [recentEvents]
  /// yang dibatasi backend (mis. 5 terbaru), daftar ini memuat semua event yang
  /// benar-benar dimiliki Organizer sehingga pencarian tidak kehilangan hasil.
  final List<Map<String, dynamic>> events;

  final List<String> moderationAlerts;

  const OrganizerDashboardMetrics({
    required this.totalEvents,
    required this.draftEvents,
    required this.pendingReviewEvents,
    required this.revisionEvents,
    required this.publishedEvents,
    required this.totalTicketsSold,
    required this.pendingOrders,
    required this.totalParticipants,
    required this.attendeesCheckedIn,
    required this.grossSales,
    required this.checkInRate,
    required this.recentEvents,
    required this.events,
    required this.moderationAlerts,
  });
}

class OrganizerShellService {
  OrganizerShellService._(this._repository);

  static final OrganizerShellService instance = OrganizerShellService._(
    createOrganizerEventRepository(),
  );

  @Deprecated('Use OrganizerShellService.instance in the Organizer UI.')
  factory OrganizerShellService() => instance;

  @visibleForTesting
  OrganizerShellService.forRepository(OrganizerEventRepository repository)
    : _repository = repository;

  final OrganizerEventRepository _repository;

  /// Loads a summary for events owned by [organizerId].
  ///
  /// Ketiga permintaan hanya membutuhkan [organizerId] dan tidak saling
  /// bergantung, jadi dijalankan paralel. Sebelumnya dipanggil berurutan
  /// sehingga waktu muat Dashboard = jumlah ketiga round-trip; sekarang =
  /// round-trip terlama. `Future.wait` meneruskan error pertama apa adanya
  /// sehingga pesan kegagalan ke UI tidak berubah.
  Future<OrganizerDashboardMetrics> getDashboardMetrics(
    String organizerId,
  ) async {
    final responses = await Future.wait<Object>([
      _repository.listEvents(ownerId: organizerId),
      _repository.eventSummaries(ownerId: organizerId),
      _repository.overview(ownerId: organizerId),
    ]);
    final events = responses[0] as List<EventModel>;
    final summaries =
        responses[1] as Map<String, OrganizerEventSummary>;
    final overview = responses[2] as OrganizerOverview;

    return OrganizerDashboardMetrics(
      totalEvents: events.length,
      draftEvents: overview.draftCount,
      pendingReviewEvents: overview.pendingReviewCount,
      revisionEvents: overview.revisionCount,
      publishedEvents: overview.publishedCount,
      totalTicketsSold: overview.ticketsSold,
      pendingOrders: overview.pendingOrders,
      totalParticipants: overview.participants,
      attendeesCheckedIn: overview.checkedIn,
      grossSales: overview.grossSales,
      checkInRate: overview.participants == 0
          ? 0
          : overview.checkedIn / overview.participants,
      recentEvents: overview.recentEvents
          .map((event) => _eventEntry(event, summaries[event.id]))
          .toList(growable: false),
      events: events
          .map((event) => _eventEntry(event, summaries[event.id]))
          .toList(growable: false),
      moderationAlerts: events
          .where(
            (event) =>
                event.status == OrganizerEventStatus.pendingReview ||
                event.status == OrganizerEventStatus.revisionRequested ||
                event.status == OrganizerEventStatus.rejected,
          )
          .map((event) {
            final note = event.reviewNote;
            return note == null || note.trim().isEmpty
                ? 'Event "${event.title}" berstatus ${event.statusLabel}.'
                : 'Event "${event.title}": $note';
          })
          .toList(growable: false),
    );
  }

  /// Bentuk ringkas satu event untuk kartu Dashboard.
  ///
  /// Dipakai bersama oleh [recentEvents] dan [events] agar kedua daftar memakai
  /// field yang sama (`id`, `title`, `status`, `tickets_sold`, `participants`,
  /// dst.) dan kartu tidak perlu tahu asal datanya.
  static Map<String, dynamic> _eventEntry(
    EventModel event,
    OrganizerEventSummary? summary,
  ) {
    return <String, dynamic>{
      'id': event.id,
      'title': event.title,
      'category': event.category ?? '',
      'status': event.status,
      'poster_url': event.posterUrl ?? '',
      'event_type': event.eventType,
      'start_date': event.startDateTime.toLocal().toString().split(' ').first,
      'tickets_sold': summary?.ticketsSold ?? 0,
      'participants': summary?.participants ?? 0,
      'location': event.location ?? event.onlineUrl ?? '-',
    };
  }
}
