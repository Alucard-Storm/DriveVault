import 'package:maplibre_gl/maplibre_gl.dart' show LatLng, LatLngBounds;

import '../../core/utils/geo_utils.dart';
import '../database/app_database.dart';

class SpeedSample {
  const SpeedSample({required this.distanceIntoTripM, required this.speedMps});

  final double distanceIntoTripM;
  final double speedMps;
}

class ElevationSample {
  const ElevationSample({
    required this.distanceIntoTripM,
    required this.altitudeM,
  });

  final double distanceIntoTripM;
  final double altitudeM;
}

/// Speed at each accepted GPS fix, plotted against cumulative distance into
/// the trip rather than elapsed time — more useful for "how did my speed
/// vary along the route". Points with no reported speed are skipped rather
/// than plotted as a false zero.
List<SpeedSample> speedSeries(List<TripPoint> points) {
  final samples = <SpeedSample>[];
  var distanceM = 0.0;
  for (var i = 0; i < points.length; i++) {
    if (i > 0) {
      distanceM += haversineDistanceMeters(
        lat1: points[i - 1].latitude,
        lng1: points[i - 1].longitude,
        lat2: points[i].latitude,
        lng2: points[i].longitude,
      );
    }
    final speed = points[i].speedMps;
    if (speed != null) {
      samples.add(SpeedSample(distanceIntoTripM: distanceM, speedMps: speed));
    }
  }
  return samples;
}

/// Altitude at each GPS fix, plotted against cumulative distance into the
/// trip. Points with no reported altitude are skipped.
List<ElevationSample> elevationSeries(List<TripPoint> points) {
  final samples = <ElevationSample>[];
  var distanceM = 0.0;
  for (var i = 0; i < points.length; i++) {
    if (i > 0) {
      distanceM += haversineDistanceMeters(
        lat1: points[i - 1].latitude,
        lng1: points[i - 1].longitude,
        lat2: points[i].latitude,
        lng2: points[i].longitude,
      );
    }
    final altitude = points[i].altitudeM;
    if (altitude != null) {
      samples.add(
        ElevationSample(distanceIntoTripM: distanceM, altitudeM: altitude),
      );
    }
  }
  return samples;
}

/// The trip's route as map coordinates, in order, for drawing a polyline.
List<LatLng> routeCoordinates(List<TripPoint> points) {
  return points.map((p) => LatLng(p.latitude, p.longitude)).toList();
}

/// The smallest bounding box containing every coordinate, for framing the
/// map camera to the whole route. Throws if [coordinates] is empty — callers
/// should only call this once they've already checked for a non-empty route.
LatLngBounds boundsFor(List<LatLng> coordinates) {
  var minLat = coordinates.first.latitude;
  var maxLat = coordinates.first.latitude;
  var minLng = coordinates.first.longitude;
  var maxLng = coordinates.first.longitude;
  for (final c in coordinates) {
    if (c.latitude < minLat) minLat = c.latitude;
    if (c.latitude > maxLat) maxLat = c.latitude;
    if (c.longitude < minLng) minLng = c.longitude;
    if (c.longitude > maxLng) maxLng = c.longitude;
  }
  return LatLngBounds(
    southwest: LatLng(minLat, minLng),
    northeast: LatLng(maxLat, maxLng),
  );
}
