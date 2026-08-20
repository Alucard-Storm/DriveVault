import '../database/app_database.dart';

/// Trip counts bucketed by local hour-of-day (0-23), for a commute-shape
/// chart. Always has all 24 keys, zero-filled, so callers don't need to
/// special-case a missing hour.
class HourOfDayDistribution {
  const HourOfDayDistribution(this.tripCountByHour);

  final Map<int, int> tripCountByHour;
}

/// Trip counts bucketed by local weekday, using [DateTime.weekday]'s
/// 1 (Monday) through 7 (Sunday) numbering. Always has all 7 keys,
/// zero-filled.
class DayOfWeekDistribution {
  const DayOfWeekDistribution(this.tripCountByWeekday);

  final Map<int, int> tripCountByWeekday;
}

/// Average distance/duration split by weekday vs. weekend
/// ([DateTime.weekday] 6-7), for a "commuter vs. leisure driver" contrast.
class WeekdayWeekendComparison {
  const WeekdayWeekendComparison({
    required this.avgDistanceMWeekday,
    required this.avgDistanceMWeekend,
    required this.avgDurationSWeekday,
    required this.avgDurationSWeekend,
  });

  final double avgDistanceMWeekday;
  final double avgDistanceMWeekend;
  final double avgDurationSWeekday;
  final double avgDurationSWeekend;
}

/// Distance/duration profile across all trips.
class TripLengthProfile {
  const TripLengthProfile({
    required this.averageDistanceM,
    required this.averageDurationS,
    required this.medianDistanceM,
  });

  final double averageDistanceM;
  final double averageDurationS;
  final double medianDistanceM;
}

/// Pure aggregation over completed trips, grouped by time-of-day/weekday
/// rather than by calendar period — a different axis from
/// [AnalyticsEngine], kept as a sibling file rather than an extension of it.
/// Same local-time-boundary convention as [AnalyticsEngine]: grouping by
/// `startedAt`'s local hour/weekday, matching the dashboard's existing
/// local-calendar-boundary convention.
///
/// Explicitly out of scope: acceleration/braking/cornering — the README
/// ties those to OBD-II telemetry, deferred with the rest of Phase 5's
/// hardware-dependent scope.
class DrivingPatternEngine {
  const DrivingPatternEngine._();

  static HourOfDayDistribution hourOfDayDistribution(
    List<Trip> completedTrips,
  ) {
    final counts = {for (var h = 0; h < 24; h++) h: 0};
    for (final t in completedTrips) {
      counts[t.startedAt.hour] = counts[t.startedAt.hour]! + 1;
    }
    return HourOfDayDistribution(counts);
  }

  static DayOfWeekDistribution dayOfWeekDistribution(
    List<Trip> completedTrips,
  ) {
    final counts = {for (var d = 1; d <= 7; d++) d: 0};
    for (final t in completedTrips) {
      counts[t.startedAt.weekday] = counts[t.startedAt.weekday]! + 1;
    }
    return DayOfWeekDistribution(counts);
  }

  static bool _isWeekend(DateTime t) =>
      t.weekday == DateTime.saturday || t.weekday == DateTime.sunday;

  static WeekdayWeekendComparison weekdayVsWeekend(
    List<Trip> completedTrips,
  ) {
    final weekday = completedTrips.where((t) => !_isWeekend(t.startedAt));
    final weekend = completedTrips.where((t) => _isWeekend(t.startedAt));

    double avg(Iterable<Trip> trips, double Function(Trip) value) {
      if (trips.isEmpty) return 0;
      return trips.fold(0.0, (sum, t) => sum + value(t)) / trips.length;
    }

    return WeekdayWeekendComparison(
      avgDistanceMWeekday: avg(weekday, (t) => t.distanceM),
      avgDistanceMWeekend: avg(weekend, (t) => t.distanceM),
      avgDurationSWeekday: avg(weekday, (t) => t.durationS.toDouble()),
      avgDurationSWeekend: avg(weekend, (t) => t.durationS.toDouble()),
    );
  }

  static TripLengthProfile tripLengthProfile(List<Trip> completedTrips) {
    if (completedTrips.isEmpty) {
      return const TripLengthProfile(
        averageDistanceM: 0,
        averageDurationS: 0,
        medianDistanceM: 0,
      );
    }

    final totalDistanceM =
        completedTrips.fold(0.0, (sum, t) => sum + t.distanceM);
    final totalDurationS =
        completedTrips.fold(0, (sum, t) => sum + t.durationS);

    final sortedDistances = completedTrips.map((t) => t.distanceM).toList()
      ..sort();
    final mid = sortedDistances.length ~/ 2;
    final medianDistanceM = sortedDistances.length.isOdd
        ? sortedDistances[mid]
        : (sortedDistances[mid - 1] + sortedDistances[mid]) / 2;

    return TripLengthProfile(
      averageDistanceM: totalDistanceM / completedTrips.length,
      averageDurationS: totalDurationS / completedTrips.length,
      medianDistanceM: medianDistanceM,
    );
  }
}
