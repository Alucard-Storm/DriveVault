import '../database/app_database.dart';

/// Aggregate stats for a single calendar day (local time).
class DayStats {
  const DayStats({
    required this.day,
    required this.distanceM,
    required this.durationS,
    required this.tripCount,
    required this.maxSpeedMps,
  });

  final DateTime day;
  final double distanceM;
  final int durationS;
  final int tripCount;
  final double maxSpeedMps;
}

/// Aggregate stats for a single calendar month (local time).
class MonthStats {
  const MonthStats({
    required this.year,
    required this.month,
    required this.totalDistanceM,
    required this.totalDurationS,
    required this.tripCount,
    required this.averageTripDistanceM,
    required this.mostActiveDay,
    required this.longestTrip,
  });

  final int year;
  final int month;
  final double totalDistanceM;
  final int totalDurationS;
  final int tripCount;
  final double averageTripDistanceM;

  /// The day with the most trips this month (activity = trip count, kept
  /// distinct from "most distance" metrics). Null if the month has no trips.
  final DayStats? mostActiveDay;
  final Trip? longestTrip;
}

/// Aggregate stats for a single calendar year (local time).
class YearStats {
  const YearStats({
    required this.year,
    required this.totalDistanceM,
    required this.totalDurationS,
    required this.tripCount,
    required this.longestTrip,
    required this.monthlyBreakdown,
  });

  final int year;
  final double totalDistanceM;
  final int totalDurationS;
  final int tripCount;
  final Trip? longestTrip;

  /// Twelve [MonthStats], January through December, for the distance-trend
  /// and driving-time-trend charts.
  final List<MonthStats> monthlyBreakdown;
}

class LifetimeStats {
  const LifetimeStats({
    required this.totalDistanceM,
    required this.totalDurationS,
    required this.tripCount,
    required this.longestTrip,
  });

  final double totalDistanceM;
  final int totalDurationS;
  final int tripCount;
  final Trip? longestTrip;
}

/// Personal milestones, per README's own example set. Deliberately excludes
/// "Cities Visited" — that only appears in README's narrative prose/examples,
/// never as a Phase 2 roadmap checklist item, and start_city/end_city are
/// still null (no offline reverse-geocoding exists yet). Not an oversight.
class PersonalRecords {
  const PersonalRecords({
    required this.highestRecordedSpeedMps,
    required this.longestTrip,
    required this.mostDistanceInOneDay,
    required this.mostDistanceInOneMonth,
    required this.mostActiveMonth,
  });

  final double highestRecordedSpeedMps;
  final Trip? longestTrip;
  final DayStats? mostDistanceInOneDay;
  final MonthStats? mostDistanceInOneMonth;

  /// By trip count, not distance — kept distinct from
  /// [mostDistanceInOneMonth].
  final MonthStats? mostActiveMonth;
}

/// Pure computation over completed trips: no Drift/DB dependency, so it's
/// fully testable with synthetic data (same pattern as TripRecordingEngine).
/// All grouping uses local-time calendar boundaries, matching the existing
/// dashboard's `DateTime(now.year, now.month, now.day)` convention — using
/// UTC would shift trips near midnight into the wrong day.
///
/// Ties (e.g. two days with equal distance) are broken by first occurrence
/// in ascending start-time order, since callers pass trips already sorted
/// that way (e.g. TripDao.getAllTrips()).
class AnalyticsEngine {
  const AnalyticsEngine._();

  /// Trips still being recorded (`endedAt == null`) must never reach any
  /// stat or record computation below — this filter is the enforcement
  /// point.
  static List<Trip> completedOnly(List<Trip> trips) =>
      trips.where((t) => t.endedAt != null).toList();

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

  static DayStats statsForDay(List<Trip> completedTrips, DateTime day) {
    final dayTrips =
        completedTrips.where((t) => _isSameDay(t.startedAt, day)).toList();
    return DayStats(
      day: _dayOf(day),
      distanceM: dayTrips.fold(0.0, (sum, t) => sum + t.distanceM),
      durationS: dayTrips.fold(0, (sum, t) => sum + t.durationS),
      tripCount: dayTrips.length,
      maxSpeedMps: dayTrips.fold(
        0.0,
        (max, t) => t.maximumSpeedMps > max ? t.maximumSpeedMps : max,
      ),
    );
  }

  static MonthStats statsForMonth(
    List<Trip> completedTrips,
    int year,
    int month,
  ) {
    final monthTrips = completedTrips
        .where((t) => t.startedAt.year == year && t.startedAt.month == month)
        .toList();

    final totalDistanceM =
        monthTrips.fold(0.0, (sum, t) => sum + t.distanceM);
    final totalDurationS = monthTrips.fold(0, (sum, t) => sum + t.durationS);

    Trip? longestTrip;
    for (final t in monthTrips) {
      if (longestTrip == null || t.distanceM > longestTrip.distanceM) {
        longestTrip = t;
      }
    }

    DayStats? mostActiveDay;
    final seenDays = <DateTime>{};
    for (final t in monthTrips) {
      final day = _dayOf(t.startedAt);
      if (!seenDays.add(day)) continue;
      final candidate = statsForDay(monthTrips, day);
      if (mostActiveDay == null || candidate.tripCount > mostActiveDay.tripCount) {
        mostActiveDay = candidate;
      }
    }

    return MonthStats(
      year: year,
      month: month,
      totalDistanceM: totalDistanceM,
      totalDurationS: totalDurationS,
      tripCount: monthTrips.length,
      averageTripDistanceM:
          monthTrips.isEmpty ? 0 : totalDistanceM / monthTrips.length,
      mostActiveDay: mostActiveDay,
      longestTrip: longestTrip,
    );
  }

  static YearStats statsForYear(List<Trip> completedTrips, int year) {
    final yearTrips =
        completedTrips.where((t) => t.startedAt.year == year).toList();

    final totalDistanceM = yearTrips.fold(0.0, (sum, t) => sum + t.distanceM);
    final totalDurationS = yearTrips.fold(0, (sum, t) => sum + t.durationS);

    Trip? longestTrip;
    for (final t in yearTrips) {
      if (longestTrip == null || t.distanceM > longestTrip.distanceM) {
        longestTrip = t;
      }
    }

    return YearStats(
      year: year,
      totalDistanceM: totalDistanceM,
      totalDurationS: totalDurationS,
      tripCount: yearTrips.length,
      longestTrip: longestTrip,
      monthlyBreakdown: [
        for (var m = 1; m <= 12; m++) statsForMonth(yearTrips, year, m),
      ],
    );
  }

  static LifetimeStats lifetimeStats(List<Trip> completedTrips) {
    final totalDistanceM =
        completedTrips.fold(0.0, (sum, t) => sum + t.distanceM);
    final totalDurationS =
        completedTrips.fold(0, (sum, t) => sum + t.durationS);

    Trip? longestTrip;
    for (final t in completedTrips) {
      if (longestTrip == null || t.distanceM > longestTrip.distanceM) {
        longestTrip = t;
      }
    }

    return LifetimeStats(
      totalDistanceM: totalDistanceM,
      totalDurationS: totalDurationS,
      tripCount: completedTrips.length,
      longestTrip: longestTrip,
    );
  }

  static PersonalRecords computeRecords(List<Trip> completedTrips) {
    final highestRecordedSpeedMps = completedTrips.fold(
      0.0,
      (max, t) => t.maximumSpeedMps > max ? t.maximumSpeedMps : max,
    );

    Trip? longestTrip;
    for (final t in completedTrips) {
      if (longestTrip == null || t.distanceM > longestTrip.distanceM) {
        longestTrip = t;
      }
    }

    DayStats? mostDistanceInOneDay;
    final seenDays = <DateTime>{};
    for (final t in completedTrips) {
      final day = _dayOf(t.startedAt);
      if (!seenDays.add(day)) continue;
      final candidate = statsForDay(completedTrips, day);
      if (mostDistanceInOneDay == null ||
          candidate.distanceM > mostDistanceInOneDay.distanceM) {
        mostDistanceInOneDay = candidate;
      }
    }

    MonthStats? mostDistanceInOneMonth;
    MonthStats? mostActiveMonth;
    final seenMonths = <(int, int)>{};
    for (final t in completedTrips) {
      final key = (t.startedAt.year, t.startedAt.month);
      if (!seenMonths.add(key)) continue;
      final candidate = statsForMonth(completedTrips, key.$1, key.$2);
      if (mostDistanceInOneMonth == null ||
          candidate.totalDistanceM > mostDistanceInOneMonth.totalDistanceM) {
        mostDistanceInOneMonth = candidate;
      }
      if (mostActiveMonth == null ||
          candidate.tripCount > mostActiveMonth.tripCount) {
        mostActiveMonth = candidate;
      }
    }

    return PersonalRecords(
      highestRecordedSpeedMps: highestRecordedSpeedMps,
      longestTrip: longestTrip,
      mostDistanceInOneDay: mostDistanceInOneDay,
      mostDistanceInOneMonth: mostDistanceInOneMonth,
      mostActiveMonth: mostActiveMonth,
    );
  }
}
