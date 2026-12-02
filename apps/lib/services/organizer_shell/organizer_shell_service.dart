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
  /// Daftar event dan ringkasan operasional dimuat paralel. Data overview
  /// diturunkan dari keduanya agar Dashboard tidak meminta agregasi ketiga yang
  /// menghitung ulang statistik setiap event di server.
  Future<OrganizerDashboardMetrics> getDashboardMetrics(
    String organizerId,
  ) async {
    final responses = await Future.wait<Object>([
      _repository.listEvents(ownerId: organizerId),
      _repository.eventSummaries(ownerId: organizerId),
    ]);
    final events = responses[0] as List<EventModel>;
    final summaries = responses[1] as Map<String, OrganizerEventSummary>;
    final eventSummaries = events
        .map(
          (event) =>
              summaries[event.id] ?? OrganizerEventSummary.empty(event.id),
        )
        .toList(growable: false);
    final ticketsSold = eventSummaries.fold<int>(
      0,
      (total, summary) => total + summary.ticketsSold,
    );
    final pendingOrders = eventSummaries.fold<int>(
      0,
      (total, summary) => total + summary.pendingOrders,
    );
    final participants = eventSummaries.fold<int>(
      0,
      (total, summary) => total + summary.participants,
    );
    final checkedIn = eventSummaries.fold<int>(
      0,
      (total, summary) => total + summary.checkedIn,
    );
    final grossSales = eventSummaries.fold<double>(
      0,
      (total, summary) => total + summary.grossSales,
    );

    return OrganizerDashboardMetrics(
      totalEvents: events.length,
      draftEvents: events
          .where((event) => event.status == OrganizerEventStatus.draft)
          .length,
      pendingReviewEvents: events
          .where((event) => event.status == OrganizerEventStatus.pendingReview)
          .length,
      revisionEvents: events
          .where(
            (event) => event.status == OrganizerEventStatus.revisionRequested,
          )
          .length,
      publishedEvents: events
          .where((event) => OrganizerEventStatus.isPublishedLike(event.status))
          .length,
      totalTicketsSold: ticketsSold,
      pendingOrders: pendingOrders,
      totalParticipants: participants,
      attendeesCheckedIn: checkedIn,
      grossSales: grossSales,
      checkInRate: participants == 0 ? 0 : checkedIn / participants,
      recentEvents: events
          .take(5)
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
