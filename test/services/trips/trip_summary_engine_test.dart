import 'package:drivevault/services/analytics/analytics_engine.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/trips/trip_summary_engine.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip({
  required DateTime startedAt,
  double distanceM = 0,
  int durationS = 0,
}) {
  return Trip(
    id: 'trip-1',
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
  group('TripSummaryEngine.summarize', () {
    test('phrases a short local trip as an errand', () {
      final trip = _trip(
        startedAt: DateTime(2026, 3, 1, 10, 0),
        distanceM: 2000,
        durationS: 300,
      );

      final narrative = TripSummaryEngine.summarize(trip);

      expect(narrative.headline, contains('errand'));
      expect(narrative.details.first, contains('2.0 km'));
    });

    test('phrases a long trip as a journey/road trip, not an errand', () {
      final trip = _trip(
        startedAt: DateTime(2026, 3, 1, 10, 0),
        distanceM: 120000,
        durationS: 7200,
      );

      final narrative = TripSummaryEngine.summarize(trip);

      expect(narrative.headline, contains('road trip'));
    });

    test('a morning start and an evening start produce different headlines',
        () {
      final morning = _trip(
        startedAt: DateTime(2026, 3, 1, 8, 0),
        distanceM: 5000,
        durationS: 600,
      );
      final evening = _trip(
        startedAt: DateTime(2026, 3, 1, 19, 0),
        distanceM: 5000,
        durationS: 600,
      );

      final morningNarrative = TripSummaryEngine.summarize(morning);
      final eveningNarrative = TripSummaryEngine.summarize(evening);

      expect(morningNarrative.headline, contains('morning'));
      expect(eveningNarrative.headline, contains('evening'));
      expect(morningNarrative.headline, isNot(eveningNarrative.headline));
    });

    test('adds a "longer than typical" line when contextStats says so', () {
      final trip = _trip(
        startedAt: DateTime(2026, 3, 1, 10, 0),
        distanceM: 50000,
        durationS: 1800,
      );
      const stats = LifetimeStats(
        totalDistanceM: 60000, // avg over 3 trips = 20000, ratio 2.5x
        totalDurationS: 3600,
        tripCount: 3,
        longestTrip: null,
      );

      final narrative =
          TripSummaryEngine.summarize(trip, contextStats: stats);

      expect(
        narrative.details.any((d) => d.contains('Longer than your typical')),
        isTrue,
      );
    });

    test('omits the comparison line when contextStats is absent', () {
      final trip = _trip(
        startedAt: DateTime(2026, 3, 1, 10, 0),
        distanceM: 5000,
        durationS: 600,
      );

      final narrative = TripSummaryEngine.summarize(trip);

      expect(
        narrative.details.any((d) => d.contains('typical')),
        isFalse,
      );
    });

    test('a zero-distance/duration trip does not crash or produce NaN/Inf',
        () {
      final trip = _trip(startedAt: DateTime(2026, 3, 1, 10, 0));

      final narrative = TripSummaryEngine.summarize(trip);

      expect(narrative.headline, isNotEmpty);
      expect(narrative.details, isNotEmpty);
      expect(narrative.details.first, contains('0.0 km'));
    });
  });
}
