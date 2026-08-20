import '../analytics/analytics_engine.dart';
import '../database/app_database.dart';

/// A structured, human-readable description of a trip. Deliberately not a
/// raw string — a `List<String>` of details lets the trip-detail screen lay
/// each fact out as its own line rather than parsing prose. Named
/// `TripNarrative` rather than `TripSummary` since that name is already
/// taken by the distance/duration aggregate in `TripDao`.
class TripNarrative {
  const TripNarrative({required this.headline, required this.details});

  final String headline;
  final List<String> details;
}

/// Phrases a trip's headline/details from its own numbers plus, optionally,
/// lifetime context. This is the pure-Dart substitute for Phase 6's
/// deferred "AI-assisted journey descriptions" — templated, not generated,
/// so it needs no LLM API key and no third-party data sharing.
class TripSummaryEngine {
  const TripSummaryEngine._();

  static TripNarrative summarize(Trip trip, {LifetimeStats? contextStats}) {
    final headline =
        '${_timeOfDayLabel(trip.startedAt)} ${_lengthLabel(trip.distanceM)}';

    final details = <String>[
      '${_km(trip.distanceM)} in ${_minutes(trip.durationS)}',
      if (trip.durationS > 0)
        'Averaged ${(trip.averageSpeedMps * 3.6).round()} km/h',
    ];

    final comparison = _comparisonLine(trip, contextStats);
    if (comparison != null) details.add(comparison);

    return TripNarrative(headline: headline, details: details);
  }

  static String _timeOfDayLabel(DateTime startedAt) {
    final hour = startedAt.hour;
    if (hour >= 5 && hour < 12) return 'A morning';
    if (hour >= 12 && hour < 17) return 'An afternoon';
    if (hour >= 17 && hour < 21) return 'An evening';
    return 'A late-night';
  }

  static String _lengthLabel(double distanceM) {
    if (distanceM < 3000) return 'errand';
    if (distanceM < 15000) return 'drive';
    if (distanceM < 80000) return 'journey';
    return 'road trip';
  }

  static String _km(double meters) => '${(meters / 1000).toStringAsFixed(1)} km';

  static String _minutes(int seconds) {
    final minutes = (seconds / 60).round();
    return minutes <= 1 ? '$minutes minute' : '$minutes minutes';
  }

  /// Null when there's nothing meaningful to compare against — no context
  /// given, or a lifetime history too thin (< 2 trips, since this trip is
  /// presumably already counted in it) to call anything "typical" yet.
  static String? _comparisonLine(Trip trip, LifetimeStats? contextStats) {
    if (contextStats == null || contextStats.tripCount < 2) return null;

    final averageDistanceM = contextStats.totalDistanceM / contextStats.tripCount;
    if (averageDistanceM <= 0) return null;

    final ratio = trip.distanceM / averageDistanceM;
    if (ratio >= 1.5) return 'Longer than your typical trip';
    if (ratio <= 0.5) return 'Shorter than your typical trip';
    return null;
  }
}
