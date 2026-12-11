import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/trip_points_table.dart';
import '../tables/trips_table.dart';

part 'trip_dao.g.dart';

/// Aggregate stats over a set of trips (a date range, or a vehicle's
/// lifetime), used by the dashboard and vehicle screens.
class TripSummary {
  const TripSummary({
    required this.totalDistanceM,
    required this.totalDurationS,
    required this.tripCount,
  });

  final double totalDistanceM;
  final int totalDurationS;
  final int tripCount;

  static const empty = TripSummary(
    totalDistanceM: 0,
    totalDurationS: 0,
    tripCount: 0,
  );
}

@DriftAccessor(tables: [Trips, TripPoints])
class TripDao extends DatabaseAccessor<AppDatabase> with _$TripDaoMixin {
  TripDao(super.db);

  Stream<List<Trip>> watchAllTrips() =>
      (select(trips)..orderBy([(t) => OrderingTerm.desc(t.startedAt)])).watch();

  Stream<List<Trip>> watchRecentTrips(int limit) => (select(trips)
        ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
        ..limit(limit))
      .watch();

  Future<Trip?> getTripById(String id) =>
      (select(trips)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Creates the trip row immediately when recording starts (endedAt is
  /// left null) so a mid-trip crash doesn't silently lose the trip.
  Future<void> startTrip({
    required String id,
    required String vehicleId,
    required DateTime startedAt,
    double? startLat,
    double? startLng,
  }) {
    return into(trips).insert(TripsCompanion.insert(
      id: id,
      vehicleId: vehicleId,
      startedAt: startedAt,
      startLat: Value(startLat),
      startLng: Value(startLng),
    ));
  }

  /// Backfills the start coordinates once the first GPS fix of the trip
  /// arrives (unknown at [startTrip] time, since recording begins before
  /// any fix has been received).
  Future<void> setStartLocation({
    required String id,
    required double lat,
    required double lng,
  }) {
    return (update(trips)..where((t) => t.id.equals(id))).write(
      TripsCompanion(startLat: Value(lat), startLng: Value(lng)),
    );
  }

  /// Writes the final summary fields when recording stops.
  Future<void> finalizeTrip({
    required String id,
    required DateTime endedAt,
    required double distanceM,
    required int durationS,
    required int movingDurationS,
    required int stoppedDurationS,
    required double averageSpeedMps,
    required double maximumSpeedMps,
    double? endLat,
    double? endLng,
  }) {
    return (update(trips)..where((t) => t.id.equals(id))).write(
      TripsCompanion(
        endedAt: Value(endedAt),
        distanceM: Value(distanceM),
        durationS: Value(durationS),
        movingDurationS: Value(movingDurationS),
        stoppedDurationS: Value(stoppedDurationS),
        averageSpeedMps: Value(averageSpeedMps),
        maximumSpeedMps: Value(maximumSpeedMps),
        endLat: Value(endLat),
        endLng: Value(endLng),
      ),
    );
  }

  /// Batched insert of trip points, called periodically while recording
  /// rather than holding the whole trip in memory.
  Future<void> insertTripPointsBatch(List<TripPointsCompanion> points) {
    if (points.isEmpty) return Future.value();
    return batch((b) => b.insertAll(tripPoints, points));
  }

  Future<TripSummary> summaryForRange(
    DateTime start,
    DateTime end, {
    String? vehicleId,
  }) async {
    final query = selectOnly(trips)
      ..addColumns([trips.distanceM.sum(), trips.durationS.sum(), trips.id.count()])
      ..where(trips.startedAt.isBetweenValues(start, end));
    if (vehicleId != null) {
      query.where(trips.vehicleId.equals(vehicleId));
    }
    final row = await query.getSingle();
    return TripSummary(
      totalDistanceM: row.read(trips.distanceM.sum()) ?? 0,
      totalDurationS: row.read(trips.durationS.sum()) ?? 0,
      tripCount: row.read(trips.id.count()) ?? 0,
    );
  }

  Future<TripSummary> lifetimeSummaryForVehicle(String vehicleId) async {
    final query = selectOnly(trips)
      ..addColumns([trips.distanceM.sum(), trips.durationS.sum(), trips.id.count()])
      ..where(trips.vehicleId.equals(vehicleId));
    final row = await query.getSingle();
    return TripSummary(
      totalDistanceM: row.read(trips.distanceM.sum()) ?? 0,
      totalDurationS: row.read(trips.durationS.sum()) ?? 0,
      tripCount: row.read(trips.id.count()) ?? 0,
    );
  }

  /// All trips (optionally for one vehicle), for client-side grouping and
  /// personal-records computation in [AnalyticsEngine] — trip counts for a
  /// personal driving journal are small enough that this is simpler and far
  /// more testable than nested SQL GROUP BY aggregates.
  Future<List<Trip>> getAllTrips({String? vehicleId}) {
    final query = select(trips)
      ..orderBy([(t) => OrderingTerm.asc(t.startedAt)]);
    if (vehicleId != null) {
      query.where((t) => t.vehicleId.equals(vehicleId));
    }
    return query.get();
  }

  /// Samples inside a lat/lng box, in time order, for the road map. With
  /// [since], only samples recorded at or after that time.
  ///
  /// shortcut: a plain range scan with no index, and the antimeridian isn't
  /// handled; add an index on (latitude, longitude) if this gets slow.
  Future<List<TripPoint>> getPointsInBounds({
    required double south,
    required double west,
    required double north,
    required double east,
    DateTime? since,
  }) {
    final query = select(tripPoints)
      ..where((p) =>
          p.latitude.isBetweenValues(south, north) &
          p.longitude.isBetweenValues(west, east));
    if (since != null) {
      query.where((p) => p.timestamp.isBiggerOrEqualValue(since));
    }
    return (query..orderBy([(p) => OrderingTerm.asc(p.timestamp)])).get();
  }

  /// Ordered GPS samples for one trip — feeds the route polyline, speed
  /// graph, and elevation profile on the trip detail screen.
  Future<List<TripPoint>> getTripPoints(String tripId) {
    return (select(tripPoints)
          ..where((p) => p.tripId.equals(tripId))
          ..orderBy([(p) => OrderingTerm.asc(p.timestamp)]))
        .get();
  }
}
