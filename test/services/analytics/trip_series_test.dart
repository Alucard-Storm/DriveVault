import 'package:drivevault/services/analytics/trip_series.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

TripPoint _point({
  required int id,
  required double lat,
  required double lng,
  double? speedMps,
  double? altitudeM,
}) {
  return TripPoint(
    id: id,
    tripId: 'trip-1',
    timestamp: DateTime(2026, 1, 1).add(Duration(seconds: id)),
    latitude: lat,
    longitude: lng,
    speedMps: speedMps,
    altitudeM: altitudeM,
  );
}

void main() {
  group('speedSeries', () {
    test('skips points with no reported speed', () {
      final points = [
        _point(id: 0, lat: 51.5, lng: -0.1, speedMps: 10),
        _point(id: 1, lat: 51.5001, lng: -0.1, speedMps: null),
        _point(id: 2, lat: 51.5002, lng: -0.1, speedMps: 12),
      ];

      final series = speedSeries(points);

      expect(series, hasLength(2));
      expect(series[0].speedMps, 10);
      expect(series[1].speedMps, 12);
    });

    test('distance accumulates monotonically along the series', () {
      final points = [
        _point(id: 0, lat: 51.5000, lng: -0.1, speedMps: 5),
        _point(id: 1, lat: 51.5005, lng: -0.1, speedMps: 5),
        _point(id: 2, lat: 51.5010, lng: -0.1, speedMps: 5),
      ];

      final series = speedSeries(points);

      expect(series[0].distanceIntoTripM, 0);
      expect(series[1].distanceIntoTripM, greaterThan(0));
      expect(series[2].distanceIntoTripM, greaterThan(series[1].distanceIntoTripM));
    });

    test('empty and single-point lists do not throw', () {
      expect(speedSeries([]), isEmpty);
      expect(
        speedSeries([_point(id: 0, lat: 51.5, lng: -0.1, speedMps: 5)]),
        hasLength(1),
      );
    });
  });

  group('elevationSeries', () {
    test('skips points with no reported altitude', () {
      final points = [
        _point(id: 0, lat: 51.5, lng: -0.1, altitudeM: 100),
        _point(id: 1, lat: 51.5001, lng: -0.1, altitudeM: null),
        _point(id: 2, lat: 51.5002, lng: -0.1, altitudeM: 110),
      ];

      final series = elevationSeries(points);

      expect(series, hasLength(2));
      expect(series[0].altitudeM, 100);
      expect(series[1].altitudeM, 110);
    });

    test('empty list does not throw', () {
      expect(elevationSeries([]), isEmpty);
    });
  });

  group('routeCoordinates', () {
    test('preserves point order and count', () {
      final points = [
        _point(id: 0, lat: 51.50, lng: -0.10),
        _point(id: 1, lat: 51.51, lng: -0.11),
        _point(id: 2, lat: 51.52, lng: -0.12),
      ];

      final route = routeCoordinates(points);

      expect(route, hasLength(3));
      expect(route[0].latitude, 51.50);
      expect(route[2].latitude, 51.52);
    });

    test('empty list does not throw', () {
      expect(routeCoordinates([]), isEmpty);
    });
  });

  group('boundsFor', () {
    test('computes the min/max lat/lng across all coordinates', () {
      final points = [
        _point(id: 0, lat: 51.50, lng: -0.12),
        _point(id: 1, lat: 51.52, lng: -0.10),
        _point(id: 2, lat: 51.49, lng: -0.15),
      ];

      final bounds = boundsFor(routeCoordinates(points));

      // closeTo, not exact equality: LatLng's constructor normalizes
      // longitude via a mod-360 operation that introduces harmless float
      // rounding even for already-valid values.
      expect(bounds.southwest.latitude, closeTo(51.49, 1e-9));
      expect(bounds.southwest.longitude, closeTo(-0.15, 1e-9));
      expect(bounds.northeast.latitude, closeTo(51.52, 1e-9));
      expect(bounds.northeast.longitude, closeTo(-0.10, 1e-9));
    });

    test('a single coordinate produces a zero-area bounds without throwing',
        () {
      final bounds = boundsFor(routeCoordinates([
        _point(id: 0, lat: 51.5, lng: -0.1),
      ]));

      expect(bounds.southwest.latitude, 51.5);
      expect(bounds.northeast.latitude, 51.5);
    });
  });
}
