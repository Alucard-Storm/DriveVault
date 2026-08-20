import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../services/privacy/privacy_zone_engine.dart';
import '../../../services/trips/trip_summary_engine.dart';
import '../../../shared/providers/database_provider.dart';
import '../../analytics/application/analytics_providers.dart';

final tripHistoryProvider = StreamProvider<List<Trip>>((ref) {
  return ref.watch(tripDaoProvider).watchAllTrips();
});

final tripByIdProvider = FutureProvider.family<Trip?, String>((ref, id) {
  return ref.watch(tripDaoProvider).getTripById(id);
});

final tripPointsProvider =
    FutureProvider.family<List<TripPoint>, String>((ref, tripId) {
  return ref.watch(tripDaoProvider).getTripPoints(tripId);
});

final privacyZonesProvider = StreamProvider<List<PrivacyZone>>((ref) {
  return ref.watch(privacyZoneDaoProvider).watchAllZones();
});

/// A trip's points with the leading/trailing runs near any privacy zone
/// removed. Everything that displays or exports a trip's route (the map,
/// speed/elevation graphs, GPX/JSON/CSV export) must read this instead of
/// [tripPointsProvider], never the raw points — this is the single place
/// redaction is applied, rather than scattering it across each consumer.
final redactedTripPointsProvider =
    FutureProvider.family<List<TripPoint>, String>((ref, tripId) async {
  final points = await ref.watch(tripPointsProvider(tripId).future);
  final zones = await ref.watch(privacyZonesProvider.future);
  return redactedTripPoints(points, zones);
});

/// A templated, human-readable narrative for one trip — the pure-Dart
/// substitute for Phase 6's deferred "AI-assisted journey descriptions".
/// Null if the trip doesn't exist. `contextStats` comes from the active
/// vehicle's lifetime stats, so the "longer/shorter than typical" line is
/// scoped the same way the rest of the app's stats already are.
final tripNarrativeProvider =
    FutureProvider.family<TripNarrative?, String>((ref, tripId) async {
  final trip = await ref.watch(tripByIdProvider(tripId).future);
  if (trip == null) return null;
  final lifetimeStats = await ref.watch(lifetimeStatsProvider.future);
  return TripSummaryEngine.summarize(trip, contextStats: lifetimeStats);
});
