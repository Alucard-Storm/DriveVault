import 'package:drivevault/services/analytics/year_recap.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip(String id, DateTime at, double km, {double maxMps = 0}) => Trip(
      id: id,
      vehicleId: 'v',
      startedAt: at,
      endedAt: at.add(const Duration(minutes: 30)),
      distanceM: km * 1000,
      durationS: 1800,
      movingDurationS: 0,
      stoppedDurationS: 0,
      averageSpeedMps: 0,
      maximumSpeedMps: maxMps,
      createdAt: at,
    );

void main() {
  test('totals, busiest month and weekday, days driven, top speed', () {
    final recap = buildYearRecap([
      _trip('a', DateTime(2026, 3, 2, 8), 10, maxMps: 30), // Mon
      _trip('b', DateTime(2026, 3, 2, 18), 20), // same day, Mon
      _trip('c', DateTime(2026, 7, 8), 100, maxMps: 40), // Wed, longest
      _trip('d', DateTime(2025, 7, 8), 999, maxMps: 99), // other year
    ], 2026);

    expect(recap.tripCount, 3);
    expect(recap.distanceM, 130000);
    expect(recap.daysDriven, 2);
    expect(recap.busiestMonth, 7);
    expect(recap.busiestWeekday, DateTime.monday);
    expect(recap.longestTrip!.id, 'c');
    expect(recap.topSpeedMps, 40);
  });

  test('imported drives have no speed, so there is no top speed to claim', () {
    final recap =
        buildYearRecap([_trip('a', DateTime(2026, 3, 2), 10)], 2026);
    expect(recap.topSpeedMps, isNull);
  });

  test('a year with no trips is empty, not an error', () {
    final recap = buildYearRecap([], 2026);
    expect(recap.tripCount, 0);
    expect(recap.busiestMonth, isNull);
    expect(recap.busiestWeekday, isNull);
    expect(recap.longestTrip, isNull);
  });
}
