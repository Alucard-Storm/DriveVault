import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TripDao.getAllTrips / getTripPoints', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase.forTesting();
      await db.into(db.vehicles).insert(VehiclesCompanion.insert(
            id: 'vehicle-1',
            name: 'Test Car',
            make: 'Test',
            model: 'Car',
            year: 2020,
          ));
    });

    tearDown(() => db.close());

    test('getAllTrips returns all trips ordered by startedAt ascending',
        () async {
      await db.tripDao.startTrip(
        id: 'trip-b',
        vehicleId: 'vehicle-1',
        startedAt: DateTime(2026, 2, 1),
      );
      await db.tripDao.startTrip(
        id: 'trip-a',
        vehicleId: 'vehicle-1',
        startedAt: DateTime(2026, 1, 1),
      );

      final trips = await db.tripDao.getAllTrips();

      expect(trips.map((t) => t.id).toList(), ['trip-a', 'trip-b']);
    });

    test('getAllTrips filters by vehicleId when provided', () async {
      await db.into(db.vehicles).insert(VehiclesCompanion.insert(
            id: 'vehicle-2',
            name: 'Other Car',
            make: 'Other',
            model: 'Car',
            year: 2021,
          ));
      await db.tripDao.startTrip(
        id: 'trip-1',
        vehicleId: 'vehicle-1',
        startedAt: DateTime(2026, 1, 1),
      );
      await db.tripDao.startTrip(
        id: 'trip-2',
        vehicleId: 'vehicle-2',
        startedAt: DateTime(2026, 1, 2),
      );

      final trips = await db.tripDao.getAllTrips(vehicleId: 'vehicle-1');

      expect(trips, hasLength(1));
      expect(trips.single.id, 'trip-1');
    });

    test('getTripPoints returns points ordered by timestamp ascending',
        () async {
      await db.tripDao.startTrip(
        id: 'trip-1',
        vehicleId: 'vehicle-1',
        startedAt: DateTime(2026, 1, 1),
      );
      await db.tripDao.insertTripPointsBatch([
        TripPointsCompanion.insert(
          tripId: 'trip-1',
          timestamp: DateTime(2026, 1, 1, 0, 0, 10),
          latitude: 51.51,
          longitude: -0.11,
        ),
        TripPointsCompanion.insert(
          tripId: 'trip-1',
          timestamp: DateTime(2026, 1, 1, 0, 0, 0),
          latitude: 51.50,
          longitude: -0.10,
        ),
      ]);

      final points = await db.tripDao.getTripPoints('trip-1');

      expect(points, hasLength(2));
      expect(points[0].latitude, 51.50);
      expect(points[1].latitude, 51.51);
    });

    test('getTripPoints returns an empty list for a trip with no points',
        () async {
      await db.tripDao.startTrip(
        id: 'trip-1',
        vehicleId: 'vehicle-1',
        startedAt: DateTime(2026, 1, 1),
      );

      final points = await db.tripDao.getTripPoints('trip-1');

      expect(points, isEmpty);
    });
  });
}
