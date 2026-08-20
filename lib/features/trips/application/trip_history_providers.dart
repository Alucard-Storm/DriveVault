import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../services/privacy/privacy_zone_engine.dart';
import '../../../shared/providers/database_provider.dart';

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
