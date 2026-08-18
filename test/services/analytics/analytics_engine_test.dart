import 'package:drivevault/services/analytics/analytics_engine.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip({
  required String id,
  required DateTime startedAt,
  DateTime? endedAt,
  double distanceM = 0,
  int durationS = 0,
  double maximumSpeedMps = 0,
}) {
  return Trip(
    id: id,
    vehicleId: 'vehicle-1',
    startedAt: startedAt,
    endedAt: endedAt,
    distanceM: distanceM,
    durationS: durationS,
    movingDurationS: durationS,
    stoppedDurationS: 0,
    averageSpeedMps: durationS == 0 ? 0 : distanceM / durationS,
    maximumSpeedMps: maximumSpeedMps,
    createdAt: startedAt,
  );
}

void main() {
  group('AnalyticsEngine.completedOnly', () {
    test('excludes trips still being recorded (endedAt == null)', () {
      final trips = [
        _trip(id: 'done', startedAt: DateTime(2026, 3, 1), endedAt: DateTime(2026, 3, 1), distanceM: 1000),
        _trip(id: 'in-progress', startedAt: DateTime(2026, 3, 2), distanceM: 999999),
      ];

      final completed = AnalyticsEngine.completedOnly(trips);

      expect(completed, hasLength(1));
      expect(completed.single.id, 'done');
    });

    test('an in-progress trip never corrupts stats or records', () {
      final trips = [
        _trip(id: 'done', startedAt: DateTime(2026, 3, 1, 8), endedAt: DateTime(2026, 3, 1, 9), distanceM: 10000, durationS: 3600, maximumSpeedMps: 20),
        _trip(id: 'in-progress', startedAt: DateTime(2026, 3, 1, 10), distanceM: 999999, durationS: 0, maximumSpeedMps: 999),
      ];
      final completed = AnalyticsEngine.completedOnly(trips);

      final day = AnalyticsEngine.statsForDay(completed, DateTime(2026, 3, 1));
      expect(day.distanceM, 10000);
      expect(day.tripCount, 1);
      expect(day.maxSpeedMps, 20);

      final records = AnalyticsEngine.computeRecords(completed);
      expect(records.highestRecordedSpeedMps, 20);
    });
  });

  group('AnalyticsEngine.statsForDay', () {
    test('merges two trips on the same local day, different times', () {
      final trips = AnalyticsEngine.completedOnly([
        _trip(id: 'a', startedAt: DateTime(2026, 3, 1, 8), endedAt: DateTime(2026, 3, 1, 9), distanceM: 10000, durationS: 1800, maximumSpeedMps: 15),
        _trip(id: 'b', startedAt: DateTime(2026, 3, 1, 18), endedAt: DateTime(2026, 3, 1, 19), distanceM: 5000, durationS: 900, maximumSpeedMps: 25),
      ]);

      final day = AnalyticsEngine.statsForDay(trips, DateTime(2026, 3, 1));

      expect(day.tripCount, 2);
      expect(day.distanceM, 15000);
      expect(day.durationS, 2700);
      expect(day.maxSpeedMps, 25);
    });

    test('a trip just before midnight and one just after belong to different days', () {
      final trips = AnalyticsEngine.completedOnly([
        _trip(id: 'late', startedAt: DateTime(2026, 3, 1, 23, 59), endedAt: DateTime(2026, 3, 2, 0, 5), distanceM: 1000, durationS: 300),
        _trip(id: 'early', startedAt: DateTime(2026, 3, 2, 0, 1), endedAt: DateTime(2026, 3, 2, 0, 10), distanceM: 2000, durationS: 300),
      ]);

      final mar1 = AnalyticsEngine.statsForDay(trips, DateTime(2026, 3, 1));
      final mar2 = AnalyticsEngine.statsForDay(trips, DateTime(2026, 3, 2));

      // Grouped by startedAt's local calendar day, not endedAt.
      expect(mar1.tripCount, 1);
      expect(mar1.distanceM, 1000);
      expect(mar2.tripCount, 1);
      expect(mar2.distanceM, 2000);
    });

    test('a day with no trips returns zeroed stats without throwing', () {
      final day = AnalyticsEngine.statsForDay([], DateTime(2026, 3, 1));
      expect(day.tripCount, 0);
      expect(day.distanceM, 0);
      expect(day.durationS, 0);
      expect(day.maxSpeedMps, 0);
    });
  });

  group('AnalyticsEngine.statsForMonth', () {
    test('aggregates only trips within that month/year', () {
      final trips = AnalyticsEngine.completedOnly([
        _trip(id: 'feb', startedAt: DateTime(2026, 2, 28), endedAt: DateTime(2026, 2, 28), distanceM: 5000, durationS: 600),
        _trip(id: 'mar-1', startedAt: DateTime(2026, 3, 1), endedAt: DateTime(2026, 3, 1), distanceM: 10000, durationS: 1200),
        _trip(id: 'mar-2', startedAt: DateTime(2026, 3, 15), endedAt: DateTime(2026, 3, 15), distanceM: 20000, durationS: 2400),
        _trip(id: 'apr', startedAt: DateTime(2026, 4, 1), endedAt: DateTime(2026, 4, 1), distanceM: 5000, durationS: 600),
      ]);

      final march = AnalyticsEngine.statsForMonth(trips, 2026, 3);

      expect(march.tripCount, 2);
      expect(march.totalDistanceM, 30000);
      expect(march.averageTripDistanceM, 15000);
      expect(march.longestTrip?.id, 'mar-2');
    });

    test('most active day is by trip count, not distance', () {
      final trips = AnalyticsEngine.completedOnly([
        // March 1: one big trip.
        _trip(id: 'big', startedAt: DateTime(2026, 3, 1, 6), endedAt: DateTime(2026, 3, 1, 8), distanceM: 100000, durationS: 7200),
        // March 2: two small trips (more active by trip count).
        _trip(id: 'small-a', startedAt: DateTime(2026, 3, 2, 8), endedAt: DateTime(2026, 3, 2, 9), distanceM: 1000, durationS: 600),
        _trip(id: 'small-b', startedAt: DateTime(2026, 3, 2, 18), endedAt: DateTime(2026, 3, 2, 19), distanceM: 1000, durationS: 600),
      ]);

      final march = AnalyticsEngine.statsForMonth(trips, 2026, 3);

      expect(march.mostActiveDay?.tripCount, 2);
      expect(march.mostActiveDay?.day, DateTime(2026, 3, 2));
    });
  });

  group('AnalyticsEngine.statsForYear', () {
    test('monthly breakdown has exactly 12 entries, January through December', () {
      final trips = AnalyticsEngine.completedOnly([
        _trip(id: 'jun', startedAt: DateTime(2026, 6, 15), endedAt: DateTime(2026, 6, 15), distanceM: 5000, durationS: 600),
      ]);

      final year = AnalyticsEngine.statsForYear(trips, 2026);

      expect(year.monthlyBreakdown, hasLength(12));
      expect(year.monthlyBreakdown.map((m) => m.month), List.generate(12, (i) => i + 1));
      expect(year.monthlyBreakdown[5].totalDistanceM, 5000); // June = index 5
      expect(year.tripCount, 1);
      expect(year.totalDistanceM, 5000);
    });

    test('excludes trips from other years', () {
      final trips = AnalyticsEngine.completedOnly([
        _trip(id: 'y2025', startedAt: DateTime(2025, 12, 31), endedAt: DateTime(2025, 12, 31), distanceM: 5000, durationS: 600),
        _trip(id: 'y2026', startedAt: DateTime(2026, 1, 1), endedAt: DateTime(2026, 1, 1), distanceM: 3000, durationS: 400),
      ]);

      final year = AnalyticsEngine.statsForYear(trips, 2026);
      expect(year.tripCount, 1);
      expect(year.totalDistanceM, 3000);
    });
  });

  group('AnalyticsEngine.lifetimeStats', () {
    test('sums across all years', () {
      final trips = AnalyticsEngine.completedOnly([
        _trip(id: 'a', startedAt: DateTime(2024, 1, 1), endedAt: DateTime(2024, 1, 1), distanceM: 1000, durationS: 100),
        _trip(id: 'b', startedAt: DateTime(2026, 1, 1), endedAt: DateTime(2026, 1, 1), distanceM: 2000, durationS: 200),
      ]);

      final lifetime = AnalyticsEngine.lifetimeStats(trips);

      expect(lifetime.tripCount, 2);
      expect(lifetime.totalDistanceM, 3000);
      expect(lifetime.longestTrip?.id, 'b');
    });

    test('empty trip list produces zeroed stats without throwing', () {
      final lifetime = AnalyticsEngine.lifetimeStats([]);
      expect(lifetime.tripCount, 0);
      expect(lifetime.totalDistanceM, 0);
      expect(lifetime.longestTrip, isNull);
    });
  });

  group('AnalyticsEngine.computeRecords', () {
    test('computes all five records correctly from a mixed trip history', () {
      final trips = AnalyticsEngine.completedOnly([
        // Highest speed.
        _trip(id: 'fast', startedAt: DateTime(2026, 1, 5), endedAt: DateTime(2026, 1, 5), distanceM: 1000, durationS: 100, maximumSpeedMps: 40),
        // Longest trip + most distance in one day.
        _trip(id: 'long', startedAt: DateTime(2026, 2, 10), endedAt: DateTime(2026, 2, 10), distanceM: 500000, durationS: 10000, maximumSpeedMps: 30),
        // March: 3 trips (most active month by count), modest distance.
        _trip(id: 'mar-1', startedAt: DateTime(2026, 3, 1), endedAt: DateTime(2026, 3, 1), distanceM: 1000, durationS: 100),
        _trip(id: 'mar-2', startedAt: DateTime(2026, 3, 2), endedAt: DateTime(2026, 3, 2), distanceM: 1000, durationS: 100),
        _trip(id: 'mar-3', startedAt: DateTime(2026, 3, 3), endedAt: DateTime(2026, 3, 3), distanceM: 1000, durationS: 100),
      ]);

      final records = AnalyticsEngine.computeRecords(trips);

      expect(records.highestRecordedSpeedMps, 40);
      expect(records.longestTrip?.id, 'long');
      expect(records.mostDistanceInOneDay?.distanceM, 500000);
      expect(records.mostDistanceInOneMonth?.month, 2); // February, from the "long" trip
      expect(records.mostActiveMonth?.month, 3); // March, 3 trips
      expect(records.mostActiveMonth?.tripCount, 3);
    });

    test('empty trip list produces null records without throwing', () {
      final records = AnalyticsEngine.computeRecords([]);
      expect(records.highestRecordedSpeedMps, 0);
      expect(records.longestTrip, isNull);
      expect(records.mostDistanceInOneDay, isNull);
      expect(records.mostDistanceInOneMonth, isNull);
      expect(records.mostActiveMonth, isNull);
    });

    test('ties are broken deterministically by first occurrence in ascending order', () {
      final trips = AnalyticsEngine.completedOnly([
        _trip(id: 'first', startedAt: DateTime(2026, 1, 1), endedAt: DateTime(2026, 1, 1), distanceM: 1000, durationS: 100),
        _trip(id: 'second-equal', startedAt: DateTime(2026, 2, 1), endedAt: DateTime(2026, 2, 1), distanceM: 1000, durationS: 100),
      ]);

      final records = AnalyticsEngine.computeRecords(trips);
      expect(records.longestTrip?.id, 'first');
    });
  });
}
