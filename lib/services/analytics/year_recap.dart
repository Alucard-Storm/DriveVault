import '../database/app_database.dart';
import 'analytics_engine.dart';

/// A year of driving in a few headline numbers. Only totals and dates, never
/// places or routes, so it is safe to share.
class YearRecap {
  const YearRecap({
    required this.year,
    required this.tripCount,
    required this.distanceM,
    required this.durationS,
    required this.daysDriven,
    required this.longestTrip,
    required this.busiestMonth,
    required this.busiestWeekday,
    required this.topSpeedMps,
  });

  final int year;
  final int tripCount;
  final double distanceM;
  final int durationS;
  final int daysDriven;
  final Trip? longestTrip;

  /// 1-12, by distance. Null if nothing was driven.
  final int? busiestMonth;

  /// 1 = Monday .. 7 = Sunday, by trip count. Null if nothing was driven.
  final int? busiestWeekday;

  /// Null when no trip that year recorded a speed (imported drives don't).
  final double? topSpeedMps;
}

/// [completedTrips] must be finished trips only, as `allTripsProvider` gives.
YearRecap buildYearRecap(List<Trip> completedTrips, int year) {
  final stats = AnalyticsEngine.statsForYear(completedTrips, year);
  final trips = completedTrips.where((t) => t.startedAt.year == year);

  final days = {
    for (final t in trips) (t.startedAt.month, t.startedAt.day),
  };
  final perWeekday = <int, int>{};
  var topSpeed = 0.0;
  for (final t in trips) {
    perWeekday.update(t.startedAt.weekday, (n) => n + 1, ifAbsent: () => 1);
    if (t.maximumSpeedMps > topSpeed) topSpeed = t.maximumSpeedMps;
  }

  int? busiestMonth;
  var best = 0.0;
  for (final m in stats.monthlyBreakdown) {
    if (m.totalDistanceM > best) {
      best = m.totalDistanceM;
      busiestMonth = m.month;
    }
  }

  int? busiestWeekday;
  var most = 0;
  perWeekday.forEach((day, n) {
    if (n > most) {
      most = n;
      busiestWeekday = day;
    }
  });

  return YearRecap(
    year: year,
    tripCount: stats.tripCount,
    distanceM: stats.totalDistanceM,
    durationS: stats.totalDurationS,
    daysDriven: days.length,
    longestTrip: stats.longestTrip,
    busiestMonth: busiestMonth,
    busiestWeekday: busiestWeekday,
    topSpeedMps: topSpeed > 0 ? topSpeed : null,
  );
}
