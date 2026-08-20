import '../../core/utils/geo_utils.dart';
import '../database/app_database.dart';

/// The first zone whose radius contains (lat, lng), or null if the point
/// isn't inside any zone. Shared by point-level redaction below and, at
/// display time, by route-insight endpoint labeling.
PrivacyZone? zoneContaining(double lat, double lng, List<PrivacyZone> zones) {
  for (final z in zones) {
    final distanceM = haversineDistanceMeters(
      lat1: lat,
      lng1: lng,
      lat2: z.latitude,
      lng2: z.longitude,
    );
    if (distanceM <= z.radiusM) return z;
  }
  return null;
}

/// Redacts the leading/trailing runs of a trip's points that fall within
/// any privacy zone, per README's "hide the beginning and ending portions
/// of routes" framing. Only contiguous runs touching the start or end are
/// removed — a zone passed mid-route (e.g. driving past home without
/// starting/ending there) is left alone, since that's not a location the
/// route reveals as a start/end point.
List<TripPoint> redactedTripPoints(
  List<TripPoint> points,
  List<PrivacyZone> zones,
) {
  if (points.isEmpty || zones.isEmpty) return points;

  bool inAnyZone(TripPoint p) =>
      zoneContaining(p.latitude, p.longitude, zones) != null;

  var start = 0;
  while (start < points.length && inAnyZone(points[start])) {
    start++;
  }

  var end = points.length;
  while (end > start && inAnyZone(points[end - 1])) {
    end--;
  }

  return points.sublist(start, end);
}
