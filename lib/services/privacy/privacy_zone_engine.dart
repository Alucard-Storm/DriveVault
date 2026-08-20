import '../../core/utils/geo_utils.dart';
import '../database/app_database.dart';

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

  bool inAnyZone(TripPoint p) => zones.any((z) =>
      haversineDistanceMeters(
        lat1: p.latitude,
        lng1: p.longitude,
        lat2: z.latitude,
        lng2: z.longitude,
      ) <=
      z.radiusM);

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
