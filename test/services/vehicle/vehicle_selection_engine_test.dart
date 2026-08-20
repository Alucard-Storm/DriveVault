import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/vehicle/vehicle_selection_engine.dart';
import 'package:flutter_test/flutter_test.dart';

Vehicle _vehicle(String id, DateTime createdAt, {String name = 'Car'}) {
  return Vehicle(
    id: id,
    name: name,
    make: 'Make',
    model: 'Model',
    year: 2020,
    createdAt: createdAt,
  );
}

Trip _trip({
  required String id,
  required String vehicleId,
  required DateTime startedAt,
  DateTime? endedAt,
}) {
  return Trip(
    id: id,
    vehicleId: vehicleId,
    startedAt: startedAt,
    endedAt: endedAt,
    distanceM: 1000,
    durationS: 100,
    movingDurationS: 100,
    stoppedDurationS: 0,
    averageSpeedMps: 10,
    maximumSpeedMps: 20,
    createdAt: startedAt,
  );
}

void main() {
  group('resolveActiveVehicle', () {
    final vehicleA = _vehicle('a', DateTime(2026, 1, 1));
    final vehicleB = _vehicle('b', DateTime(2026, 2, 1));

    test('an explicit id that resolves to a real vehicle wins', () {
      final result = resolveActiveVehicle(
        vehicles: [vehicleA, vehicleB],
        recentTrips: [],
        explicitActiveId: 'b',
      );
      expect(result?.id, 'b');
    });

    test('an explicit id referencing a nonexistent vehicle is ignored '
        '(falls through, not treated as "no vehicle")', () {
      final result = resolveActiveVehicle(
        vehicles: [vehicleA, vehicleB],
        recentTrips: [],
        explicitActiveId: 'deleted-vehicle-id',
      );
      // Falls through to earliest-created, since no trips exist either.
      expect(result?.id, 'a');
    });

    test('the most-recently-used vehicle wins when no explicit id is set',
        () {
      final trips = [
        _trip(
          id: 't1',
          vehicleId: 'a',
          startedAt: DateTime(2026, 3, 1),
          endedAt: DateTime(2026, 3, 1),
        ),
        _trip(
          id: 't2',
          vehicleId: 'b',
          startedAt: DateTime(2026, 3, 10), // more recent
          endedAt: DateTime(2026, 3, 10),
        ),
      ];

      final result = resolveActiveVehicle(
        vehicles: [vehicleA, vehicleB],
        recentTrips: trips,
      );
      expect(result?.id, 'b');
    });

    test('in-progress trips (endedAt == null) are ignored for MRU', () {
      final trips = [
        _trip(
          id: 't1',
          vehicleId: 'a',
          startedAt: DateTime(2026, 3, 1),
          endedAt: DateTime(2026, 3, 1),
        ),
        _trip(
          id: 't2',
          vehicleId: 'b',
          startedAt: DateTime(2026, 3, 10), // more recent but in-progress
        ),
      ];

      final result = resolveActiveVehicle(
        vehicles: [vehicleA, vehicleB],
        recentTrips: trips,
      );
      expect(result?.id, 'a');
    });

    test('earliest-created wins with no trips at all', () {
      final result = resolveActiveVehicle(
        vehicles: [vehicleB, vehicleA], // deliberately out of order
        recentTrips: [],
      );
      expect(result?.id, 'a');
    });

    test('a tie on identical createdAt is broken deterministically by id',
        () {
      final sameCreatedAt = DateTime(2026, 1, 1);
      final vZ = _vehicle('z', sameCreatedAt);
      final vY = _vehicle('y', sameCreatedAt);

      final result = resolveActiveVehicle(
        vehicles: [vZ, vY],
        recentTrips: [],
      );
      expect(result?.id, 'y'); // 'y' < 'z' lexicographically
    });

    test('an empty vehicle list returns null', () {
      final result = resolveActiveVehicle(vehicles: [], recentTrips: []);
      expect(result, isNull);
    });
  });
}
