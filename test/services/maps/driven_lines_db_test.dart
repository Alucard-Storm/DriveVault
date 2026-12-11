import 'package:drift/drift.dart' show Value;
import 'package:drivevault/features/map/application/road_map_providers.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/maps/driven_lines.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('trips saved through the DAO come back as lines', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    final vehicleId = (await db.vehicleDao.watchAllVehicles().first).first.id;
    final start = DateTime(2024, 3, 1, 9);
    await db.tripDao.startTrip(id: 't', vehicleId: vehicleId, startedAt: start);
    await db.tripDao.finalizeTrip(
      id: 't',
      endedAt: start.add(const Duration(minutes: 5)),
      distanceM: 500,
      durationS: 300,
      movingDurationS: 300,
      stoppedDurationS: 0,
      averageSpeedMps: 5,
      maximumSpeedMps: 9,
    );
    await db.tripDao.insertTripPointsBatch([
      for (var i = 0; i < 5; i++)
        TripPointsCompanion.insert(
          tripId: 't',
          timestamp: start.add(Duration(seconds: i * 10)),
          latitude: 10 + i * 0.001,
          longitude: 20,
          speedMps: const Value(8),
        ),
    ]);

    final lines = drivenLines(
      await db.tripDao.getAllTrips(),
      await db.tripDao.getPointsInBounds(
        south: 9,
        west: 19,
        north: 11,
        east: 21,
      ),
      await db.privacyZoneDao.watchAllZones().first,
    );
    expect(lines, hasLength(1));

    // Points older than the cutoff are left out.
    expect(
      await db.tripDao.getPointsInBounds(
        south: 9,
        west: 19,
        north: 11,
        east: 21,
        since: start.add(const Duration(seconds: 25)),
      ),
      hasLength(2),
    );

    // A box somewhere else has none of those points.
    expect(
      await db.tripDao.getPointsInBounds(
        south: 50,
        west: 19,
        north: 51,
        east: 21,
      ),
      isEmpty,
    );
  });

  test('periods reach back to today, 7 days, this year, or forever', () {
    final now = DateTime(2026, 12, 12, 15, 30);
    expect(RoadPeriod.today.since(now), DateTime(2026, 12, 12));
    expect(RoadPeriod.week.since(now), DateTime(2026, 12, 5, 15, 30));
    expect(RoadPeriod.year.since(now), DateTime(2026));
    expect(RoadPeriod.lifetime.since(now), isNull);
  });
}
