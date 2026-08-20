import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/vehicle/fuel_engine.dart';
import 'package:flutter_test/flutter_test.dart';

FuelLog _log({
  required String id,
  required DateTime filledAt,
  required double volumeL,
  required double odometerM,
  bool isFullTank = true,
  double? costTotal,
}) {
  return FuelLog(
    id: id,
    vehicleId: 'vehicle-1',
    filledAt: filledAt,
    volumeL: volumeL,
    costTotal: costTotal,
    odometerM: odometerM,
    isFullTank: isFullTank,
    createdAt: filledAt,
  );
}

void main() {
  group('intervalEconomies', () {
    test('two full-tank logs produce one correct interval', () {
      final logs = [
        _log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 30, odometerM: 100000),
        _log(id: 'b', filledAt: DateTime(2026, 1, 15), volumeL: 40, odometerM: 600000), // +500km
      ];

      final intervals = intervalEconomies(logs);

      expect(intervals, hasLength(1));
      expect(intervals.single.distanceM, 500000);
      expect(intervals.single.fuelL, 40);
      expect(intervals.single.kmPerL, 12.5);
    });

    test('a partial fill-up between two full tanks adds to consumed fuel '
        'without producing its own interval', () {
      final logs = [
        _log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 30, odometerM: 100000),
        _log(id: 'p', filledAt: DateTime(2026, 1, 8), volumeL: 10, odometerM: 300000, isFullTank: false),
        _log(id: 'b', filledAt: DateTime(2026, 1, 15), volumeL: 35, odometerM: 600000),
      ];

      final intervals = intervalEconomies(logs);

      expect(intervals, hasLength(1)); // only A -> B, not A -> P or P -> B
      expect(intervals.single.distanceM, 500000);
      expect(intervals.single.fuelL, 45); // B's 35 + partial's 10
    });

    test("A's own volume is excluded from its interval's fuel figure", () {
      final logs = [
        _log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 100, odometerM: 0),
        _log(id: 'b', filledAt: DateTime(2026, 1, 15), volumeL: 10, odometerM: 500000),
      ];

      final intervals = intervalEconomies(logs);

      // If A's volume were wrongly included: fuelL would be 110, kmPerL ~4.5.
      expect(intervals.single.fuelL, 10);
      expect(intervals.single.kmPerL, 50);
    });

    test('non-positive distance or fuel between fills is skipped, not a '
        'negative economy or divide-by-zero', () {
      final logs = [
        _log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 30, odometerM: 100000),
        _log(id: 'b', filledAt: DateTime(2026, 1, 15), volumeL: 30, odometerM: 100000), // no distance
        _log(id: 'c', filledAt: DateTime(2026, 2, 1), volumeL: 0, odometerM: 200000), // no fuel
      ];

      final intervals = intervalEconomies(logs);

      expect(intervals, isEmpty);
    });

    test('0 or 1 logs produce no intervals without throwing', () {
      expect(intervalEconomies([]), isEmpty);
      expect(
        intervalEconomies(
          [_log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 30, odometerM: 100000)],
        ),
        isEmpty,
      );
    });
  });

  group('lifetimeAverageKmPerL', () {
    test('is total distance / total fuel, not the mean of per-interval '
        'economies (which is wrong for unequal-distance intervals)', () {
      final logs = [
        _log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 999, odometerM: 0),
        _log(id: 'b', filledAt: DateTime(2026, 1, 10), volumeL: 10, odometerM: 100000), // +100km, 10km/L
        _log(id: 'c', filledAt: DateTime(2026, 2, 1), volumeL: 60, odometerM: 1000000), // +900km, 15km/L
      ];

      final average = lifetimeAverageKmPerL(logs);

      // Mean of intervals would be (10+15)/2 = 12.5 — wrong.
      // Total/total = 1000km / 70L ≈ 14.2857.
      expect(average, closeTo(1000 / 70, 0.0001));
    });

    test('returns null when there are no valid intervals', () {
      expect(lifetimeAverageKmPerL([]), isNull);
      expect(
        lifetimeAverageKmPerL(
          [_log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 30, odometerM: 100000)],
        ),
        isNull,
      );
    });
  });

  group('totalFuelCost', () {
    test('sums non-null costTotal across all logs, including partials', () {
      final logs = [
        _log(id: 'a', filledAt: DateTime(2026, 1, 1), volumeL: 30, odometerM: 0, costTotal: 45.5),
        _log(id: 'p', filledAt: DateTime(2026, 1, 8), volumeL: 10, odometerM: 200000, isFullTank: false, costTotal: 15),
        _log(id: 'b', filledAt: DateTime(2026, 1, 15), volumeL: 35, odometerM: 500000, costTotal: null),
      ];

      expect(totalFuelCost(logs), 60.5);
    });

    test('returns 0 for an empty list', () {
      expect(totalFuelCost([]), 0);
    });
  });
}
