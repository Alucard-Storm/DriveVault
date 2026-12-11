import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

import '../../core/utils/geo_utils.dart';
import '../database/app_database.dart';
import '../import/google_timeline_importer.dart';
import '../privacy/privacy_zone_engine.dart';

/// Points closer together than this add nothing visible on the road map.
const _minSpacingM = 15.0;

/// A longer jump is a GPS dropout; joining it would paint across city blocks.
const _maxGapM = 500.0;

/// Timeline points are minutes apart, so a long gap is normal there.
const _maxImportedGapM = 20000.0;

/// One line to draw. Imported lines are straight between sparse points, so
/// they only roughly follow the road and are drawn fainter.
class DrivenLine {
  const DrivenLine(this.points, {required this.imported});

  final List<LatLng> points;
  final bool imported;
}

/// The lines to light up on the road map, privacy zones already removed.
///
/// [points] must be ordered by time within each trip. They may be only the part
/// of each trip inside the visible map, so a zone is cut out of every trip
/// rather than trimmed from its ends: the trip's real start may not be here.
///
/// shortcut: every point is loaded and processed on the UI thread; move this to
/// an isolate and simplify harder once years of trips make the map slow to open.
List<DrivenLine> drivenLines(
  List<Trip> trips,
  List<TripPoint> points,
  List<PrivacyZone> zones,
) {
  final byTrip = <String, List<TripPoint>>{};
  for (final point in points) {
    byTrip.putIfAbsent(point.tripId, () => []).add(point);
  }

  final lines = <DrivenLine>[];
  for (final trip in trips) {
    if (trip.endedAt == null) continue;
    final imported = isImportedTrip(trip);
    final maxGapM = imported ? _maxImportedGapM : _maxGapM;

    var line = <LatLng>[];
    void finishLine() {
      if (line.length > 1) lines.add(DrivenLine(line, imported: imported));
      line = [];
    }

    TripPoint? kept;
    for (final point in (byTrip[trip.id] ?? []).where(
      (p) => zoneContaining(p.latitude, p.longitude, zones) == null,
    )) {
      if (kept != null) {
        final gapM = haversineDistanceMeters(
          lat1: kept.latitude,
          lng1: kept.longitude,
          lat2: point.latitude,
          lng2: point.longitude,
        );
        if (gapM < _minSpacingM) continue;
        if (gapM > maxGapM) finishLine();
      }
      line.add(LatLng(point.latitude, point.longitude));
      kept = point;
    }
    finishLine();
  }
  return lines;
}
