import 'dart:convert';

import '../database/app_database.dart';

/// [redactedPoints] must already have any privacy-zone redaction applied.
/// Never includes trip.startLat/startLng/endLat/endLng — those are separate
/// columns from the point list and aren't covered by point-level redaction,
/// so including them here would leak an un-redacted location through a
/// back door even when the point list itself is clean.
Map<String, dynamic> toJsonMap(Trip trip, List<TripPoint> redactedPoints) {
  return {
    'startedAt': trip.startedAt.toUtc().toIso8601String(),
    'endedAt': trip.endedAt?.toUtc().toIso8601String(),
    'distanceM': trip.distanceM,
    'durationS': trip.durationS,
    'movingDurationS': trip.movingDurationS,
    'stoppedDurationS': trip.stoppedDurationS,
    'averageSpeedMps': trip.averageSpeedMps,
    'maximumSpeedMps': trip.maximumSpeedMps,
    'points': [
      for (final p in redactedPoints)
        {
          'timestamp': p.timestamp.toUtc().toIso8601String(),
          'latitude': p.latitude,
          'longitude': p.longitude,
          'speedMps': p.speedMps,
          'altitudeM': p.altitudeM,
          'accuracyM': p.accuracyM,
        },
    ],
  };
}

String toJson(Trip trip, List<TripPoint> redactedPoints) =>
    jsonEncode(toJsonMap(trip, redactedPoints));
