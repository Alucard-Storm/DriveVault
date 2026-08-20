import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/vehicle/odometer_engine.dart';
import 'package:flutter_test/flutter_test.dart';

OdometerReading _reading(DateTime recordedAt, double odometerM) {
  return OdometerReading(
    id: 'reading-1',
    vehicleId: 'vehicle-1',
    recordedAt: recordedAt,
    odometerM: odometerM,
    createdAt: recordedAt,
  );
}

Trip _trip({
  required DateTime startedAt,
  DateTime? endedAt,
  double distanceM = 0,
}) {
  return Trip(
    id: 'trip-${startedAt.millisecondsSinceEpoch}',
    vehicleId: 'vehicle-1',
    startedAt: startedAt,
    endedAt: endedAt,
    distanceM: distanceM,
    durationS: 0,
    movingDurationS: 0,
    stoppedDurationS: 0,
    averageSpeedMps: 0,
    maximumSpeedMps: 0,
    createdAt: startedAt,
  );
}

void main() {
  group('currentOdometerM', () {
    test('adds distance from trips after the reading to the anchor', () {
      final reading = _reading(DateTime(2026, 2, 1), 100000);
      final trips = [
        _trip(
          startedAt: DateTime(2026, 2, 5),
          endedAt: DateTime(2026, 2, 5),
          distanceM: 5000,
        ),
        _trip(
          startedAt: DateTime(2026, 2, 10),
          endedAt: DateTime(2026, 2, 10),
          distanceM: 3000,
        ),
      ];

      expect(currentOdometerM(reading, trips), 108000);
    });

    test('excludes trips before the reading date (the bug this pins)', () {
      final reading = _reading(DateTime(2026, 2, 1), 100000);
      final trips = [
        _trip(
          startedAt: DateTime(2026, 1, 15), // before the reading
          endedAt: DateTime(2026, 1, 15),
          distanceM: 999999,
        ),
        _trip(
          startedAt: DateTime(2026, 2, 5), // after the reading
          endedAt: DateTime(2026, 2, 5),
          distanceM: 5000,
        ),
      ];

      expect(currentOdometerM(reading, trips), 105000);
    });

    test('no trips after the reading returns the anchor unchanged', () {
      final reading = _reading(DateTime(2026, 2, 1), 100000);
      expect(currentOdometerM(reading, []), 100000);
    });

    test('excludes in-progress trips (endedAt == null)', () {
      final reading = _reading(DateTime(2026, 2, 1), 100000);
      final trips = [
        _trip(startedAt: DateTime(2026, 2, 5), distanceM: 999999),
      ];

      expect(currentOdometerM(reading, trips), 100000);
    });
  });
}
