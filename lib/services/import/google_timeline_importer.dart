import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/utils/geo_utils.dart';
import '../database/app_database.dart';
import 'google_timeline_parser.dart';

/// Marks imported trips without needing a schema column.
const _idPrefix = 'google-';

bool isImportedTrip(Trip trip) => trip.id.startsWith(_idPrefix);

/// Saves [drives] as trips of [vehicleId] and returns how many were added.
///
/// A drive overlapping any existing trip is skipped: DriveVault's own GPS
/// recording always wins, and re-importing the same file adds nothing.
Future<int> importTimelineDrives(
  AppDatabase db,
  List<TimelineDrive> drives, {
  required String vehicleId,
}) {
  return db.transaction(() async {
    final taken = [
      for (final t in await db.tripDao.getAllTrips())
        (t.startedAt, t.endedAt ?? DateTime.now()),
    ];

    var imported = 0;
    for (final drive in drives) {
      final overlaps = taken.any(
        (range) =>
            drive.startedAt.isBefore(range.$2) &&
            range.$1.isBefore(drive.endedAt),
      );
      if (overlaps) continue;

      final id = '$_idPrefix${const Uuid().v4()}';
      final durationS = drive.endedAt.difference(drive.startedAt).inSeconds;
      final distanceM = drive.distanceM ?? _pathLengthM(drive.points);

      // Max speed and moving/stopped time stay 0: Timeline doesn't know them.
      await db
          .into(db.trips)
          .insert(
            TripsCompanion.insert(
              id: id,
              vehicleId: vehicleId,
              startedAt: drive.startedAt,
              endedAt: Value(drive.endedAt),
              distanceM: Value(distanceM),
              durationS: Value(durationS),
              averageSpeedMps: Value(
                durationS == 0 ? 0 : distanceM / durationS,
              ),
              startLat: Value(drive.points.firstOrNull?.lat),
              startLng: Value(drive.points.firstOrNull?.lng),
              endLat: Value(drive.points.lastOrNull?.lat),
              endLng: Value(drive.points.lastOrNull?.lng),
            ),
          );
      await db.tripDao.insertTripPointsBatch([
        for (final point in drive.points)
          TripPointsCompanion.insert(
            tripId: id,
            timestamp: point.time,
            latitude: point.lat,
            longitude: point.lng,
          ),
      ]);
      taken.add((drive.startedAt, drive.endedAt));
      imported++;
    }
    return imported;
  });
}

double _pathLengthM(List<TimelinePoint> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += haversineDistanceMeters(
      lat1: points[i - 1].lat,
      lng1: points[i - 1].lng,
      lat2: points[i].lat,
      lng2: points[i].lng,
    );
  }
  return total;
}
