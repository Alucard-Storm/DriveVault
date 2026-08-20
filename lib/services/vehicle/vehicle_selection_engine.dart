import '../database/app_database.dart';

/// Resolves which vehicle should be considered "active" — the vehicle
/// whose stats/odometer/fuel/maintenance/tracking flows apply by default.
/// Pure, no DB dependency, same testability pattern as TripRecordingEngine.
///
/// Resolution order:
///  1. [explicitActiveId], if it resolves to a vehicle in [vehicles] — the
///     user's own choice always wins. If it references a vehicle that no
///     longer exists (e.g. after "Delete All Data" re-seeded a fresh
///     vehicle with a new id), it's treated as unset rather than as "no
///     vehicle" — falls through to the next rule.
///  2. The vehicle of the most recent trip in [recentTrips] (by
///     startedAt, completed trips only) — this doubles as "automatic
///     vehicle detection": most-recently-used vehicle stands in for real
///     detection, which would need a Bluetooth/OBD signal (deferred with
///     Phase 5's OBD-II support).
///  3. The earliest-created vehicle, ties broken by id for determinism —
///     preserves the original single-vehicle behavior exactly when there's
///     no usage history yet.
///  4. null if there are no vehicles at all.
Vehicle? resolveActiveVehicle({
  required List<Vehicle> vehicles,
  required List<Trip> recentTrips,
  String? explicitActiveId,
}) {
  if (vehicles.isEmpty) return null;

  if (explicitActiveId != null) {
    for (final v in vehicles) {
      if (v.id == explicitActiveId) return v;
    }
  }

  final completedTrips = recentTrips.where((t) => t.endedAt != null).toList()
    ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  for (final trip in completedTrips) {
    for (final v in vehicles) {
      if (v.id == trip.vehicleId) return v;
    }
  }

  final sorted = [...vehicles]..sort((a, b) {
      final byDate = a.createdAt.compareTo(b.createdAt);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
  return sorted.first;
}
