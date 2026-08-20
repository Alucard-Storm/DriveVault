import 'package:drivevault/services/analytics/driving_pattern_engine.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip({
  required String id,
  required DateTime startedAt,
  double distanceM = 0,
  int durationS = 0,
}) {
  return Trip(
    id: id,
    vehicleId: 'vehicle-1',
    startedAt: startedAt,
    endedAt: startedAt.add(Duration(seconds: durationS)),
    distanceM: distanceM,
    durationS: durationS,
    movingDurationS: durationS,
    stoppedDurationS: 0,
    averageSpeedMps: durationS == 0 ? 0 : distanceM / durationS,
    maximumSpeedMps: 0,
    createdAt: startedAt,
  );
}

void main() {
  group('DrivingPatternEngine.hourOfDayDistribution', () {
    test('produces a commute-shaped distribution for known-hour clusters',
        () {
      final trips = [
        _trip(id: '1', startedAt: DateTime(2026, 3, 2, 8, 0)),
        _trip(id: '2', startedAt: DateTime(2026, 3, 3, 8, 15)),
        _trip(id: '3', startedAt: DateTime(2026, 3, 2, 18, 0)),
      ];

      final dist = DrivingPatternEngine.hourOfDayDistribution(trips);

      expect(dist.tripCountByHour, hasLength(24));
      expect(dist.tripCountByHour[8], 2);
      expect(dist.tripCountByHour[18], 1);
      expect(dist.tripCountByHour[3], 0);
    });

    test('empty list produces all-zero buckets without throwing', () {
      final dist = DrivingPatternEngine.hourOfDayDistribution([]);
      expect(dist.tripCountByHour.values.every((c) => c == 0), isTrue);
    });
  });

  group('DrivingPatternEngine.dayOfWeekDistribution', () {
    test('buckets by DateTime.weekday, all 7 days present', () {
      final monday = DateTime(2026, 3, 2); // a Monday
      final trips = [
        _trip(id: '1', startedAt: monday),
        _trip(id: '2', startedAt: monday.add(const Duration(days: 7))),
      ];

      final dist = DrivingPatternEngine.dayOfWeekDistribution(trips);

      expect(dist.tripCountByWeekday, hasLength(7));
      expect(dist.tripCountByWeekday[DateTime.monday], 2);
      expect(dist.tripCountByWeekday[DateTime.sunday], 0);
    });
  });

  group('DrivingPatternEngine.weekdayVsWeekend', () {
    test('splits average distance/duration correctly by weekday vs. weekend',
        () {
      final monday = DateTime(2026, 3, 2); // weekday
      final saturday = DateTime(2026, 3, 7); // weekend
      final trips = [
        _trip(id: '1', startedAt: monday, distanceM: 10000, durationS: 600),
        _trip(id: '2', startedAt: monday.add(const Duration(days: 1)),
            distanceM: 20000, durationS: 1200),
        _trip(id: '3', startedAt: saturday, distanceM: 50000, durationS: 3000),
      ];

      final comparison = DrivingPatternEngine.weekdayVsWeekend(trips);

      expect(comparison.avgDistanceMWeekday, 15000);
      expect(comparison.avgDurationSWeekday, 900);
      expect(comparison.avgDistanceMWeekend, 50000);
      expect(comparison.avgDurationSWeekend, 3000);
    });

    test('an empty side of the split reports zero, not NaN', () {
      final monday = DateTime(2026, 3, 2);
      final trips = [_trip(id: '1', startedAt: monday, distanceM: 1000)];

      final comparison = DrivingPatternEngine.weekdayVsWeekend(trips);

      expect(comparison.avgDistanceMWeekend, 0);
      expect(comparison.avgDurationSWeekend, 0);
    });
  });

  group('DrivingPatternEngine.tripLengthProfile', () {
    test('computes mean and median for an odd-length list', () {
      final trips = [
        _trip(id: '1', startedAt: DateTime(2026, 3, 1), distanceM: 1000),
        _trip(id: '2', startedAt: DateTime(2026, 3, 2), distanceM: 3000),
        _trip(id: '3', startedAt: DateTime(2026, 3, 3), distanceM: 5000),
      ];

      final profile = DrivingPatternEngine.tripLengthProfile(trips);

      expect(profile.averageDistanceM, 3000);
      expect(profile.medianDistanceM, 3000);
    });

    test('computes the median as an average of the two middle values for '
        'an even-length list', () {
      final trips = [
        _trip(id: '1', startedAt: DateTime(2026, 3, 1), distanceM: 1000),
        _trip(id: '2', startedAt: DateTime(2026, 3, 2), distanceM: 2000),
        _trip(id: '3', startedAt: DateTime(2026, 3, 3), distanceM: 3000),
        _trip(id: '4', startedAt: DateTime(2026, 3, 4), distanceM: 4000),
      ];

      final profile = DrivingPatternEngine.tripLengthProfile(trips);

      expect(profile.medianDistanceM, 2500);
    });

    test('empty list produces zeroed profile without dividing by zero', () {
      final profile = DrivingPatternEngine.tripLengthProfile([]);

      expect(profile.averageDistanceM, 0);
      expect(profile.averageDurationS, 0);
      expect(profile.medianDistanceM, 0);
    });
  });
}
