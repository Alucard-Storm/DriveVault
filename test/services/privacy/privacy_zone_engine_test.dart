import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/privacy/privacy_zone_engine.dart';
import 'package:flutter_test/flutter_test.dart';

TripPoint _point(int id, double lat, double lng) {
  return TripPoint(
    id: id,
    tripId: 'trip-1',
    timestamp: DateTime(2026, 1, 1).add(Duration(seconds: id)),
    latitude: lat,
    longitude: lng,
  );
}

PrivacyZone _zone(String name, double lat, double lng, {double radiusM = 200}) {
  return PrivacyZone(
    id: name,
    name: name,
    latitude: lat,
    longitude: lng,
    radiusM: radiusM,
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  group('redactedTripPoints', () {
    test('a trip fully outside any zone is untouched', () {
      final points = [
        _point(0, 51.50, -0.10),
        _point(1, 51.55, -0.15),
        _point(2, 51.60, -0.20),
      ];
      final zones = [_zone('Home', 40.0, 40.0)]; // far away

      final result = redactedTripPoints(points, zones);

      expect(result, points);
    });

    test('leading points inside a zone are stripped, but a mid-route point '
        'near a different zone is left alone', () {
      final home = _zone('Home', 51.5000, -0.1000, radiusM: 200);
      final office = _zone('Office', 51.6000, -0.2000, radiusM: 200);
      final points = [
        _point(0, 51.5000, -0.1000), // at home -> redacted
        _point(1, 51.5001, -0.1000), // near home -> redacted
        _point(2, 51.5500, -0.1500), // en route, far from both zones
        _point(3, 51.6000, -0.2000), // passes near office mid-route
        _point(4, 51.5600, -0.1600), // back en route
        _point(5, 51.5601, -0.1601), // ends away from any zone
      ];

      final result = redactedTripPoints(points, [home, office]);

      // Only the leading run touching the start is stripped; the mid-route
      // pass through the office zone is not, since it's not contiguous
      // with the start or end.
      expect(result.map((p) => p.id), [2, 3, 4, 5]);
    });

    test('a trip fully inside a zone redacts to empty', () {
      final zone = _zone('Home', 51.5, -0.1, radiusM: 5000);
      final points = [
        _point(0, 51.50, -0.10),
        _point(1, 51.51, -0.11),
        _point(2, 51.52, -0.12),
      ];

      final result = redactedTripPoints(points, [zone]);

      expect(result, isEmpty);
    });

    test('both ends near different zones are trimmed independently', () {
      final home = _zone('Home', 51.5000, -0.1000, radiusM: 150);
      final office = _zone('Office', 51.6000, -0.2000, radiusM: 150);
      final points = [
        _point(0, 51.5000, -0.1000), // home -> redacted
        _point(1, 51.5500, -0.1500), // en route
        _point(2, 51.6000, -0.2000), // office -> redacted
      ];

      final result = redactedTripPoints(points, [home, office]);

      expect(result.map((p) => p.id), [1]);
    });

    test('no zones is a no-op', () {
      final points = [_point(0, 51.5, -0.1)];
      expect(redactedTripPoints(points, []), points);
    });

    test('no points does not throw', () {
      expect(redactedTripPoints([], [_zone('Home', 51.5, -0.1)]), isEmpty);
    });
  });

  group('zoneContaining', () {
    test('returns the zone whose radius contains the point', () {
      final home = _zone('Home', 51.5000, -0.1000, radiusM: 200);
      final office = _zone('Office', 51.6000, -0.2000, radiusM: 200);

      final result = zoneContaining(51.5001, -0.1000, [home, office]);

      expect(result?.name, 'Home');
    });

    test('returns null when the point is outside every zone', () {
      final home = _zone('Home', 51.5000, -0.1000, radiusM: 200);

      final result = zoneContaining(0, 0, [home]);

      expect(result, isNull);
    });

    test('returns null for an empty zone list', () {
      expect(zoneContaining(51.5, -0.1, []), isNull);
    });
  });
}
