import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

import '../../core/utils/geo_utils.dart';
import '../database/app_database.dart';
import '../import/google_timeline_importer.dart';
import '../privacy/privacy_zone_engine.dart';

/// Points closer together than this add nothing visible on the road map.
const _minSpacingM = 15.0;

/// A longer jump is a GPS dropout; joining it would paint across city blocks.
const _maxGapM = 500.0;

/// The lines to light up on the road map, privacy zones already removed.
///
/// [points] must be ordered by time within each trip. Imported trips are left
/// out: their points are too sparse to follow roads.
///
/// shortcut: every point is loaded and processed on the UI thread; move this to
/// an isolate and simplify harder once years of trips make the map slow to open.
List<List<LatLng>> drivenLines(
  List<Trip> trips,
  List<TripPoint> points,
  List<PrivacyZone> zones,
) {
  final byTrip = <String, List<TripPoint>>{};
  for (final point in points) {
    byTrip.putIfAbsent(point.tripId, () => []).add(point);
  }

  final lines = <List<LatLng>>[];
  for (final trip in trips) {
    if (trip.endedAt == null || isImportedTrip(trip)) continue;

    var line = <LatLng>[];
    void finishLine() {
      if (line.length > 1) lines.add(line);
      line = [];
    }

    TripPoint? kept;
    for (final point in redactedTripPoints(byTrip[trip.id] ?? [], zones)) {
      if (kept != null) {
        final gapM = haversineDistanceMeters(
          lat1: kept.latitude,
          lng1: kept.longitude,
          lat2: point.latitude,
          lng2: point.longitude,
        );
        if (gapM < _minSpacingM) continue;
        if (gapM > _maxGapM) finishLine();
      }
      line.add(LatLng(point.latitude, point.longitude));
      kept = point;
    }
    finishLine();
  }
  return lines;
}
