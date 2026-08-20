import 'dart:convert';

import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/export/trip_json_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip({double? startLat, double? startLng}) {
  final start = DateTime.utc(2026, 1, 1, 10);
  return Trip(
    id: 'trip-1',
    vehicleId: 'vehicle-1',
    startedAt: start,
    endedAt: start.add(const Duration(minutes: 10)),
    distanceM: 1000,
    durationS: 600,
    movingDurationS: 500,
    stoppedDurationS: 100,
    averageSpeedMps: 1.67,
    maximumSpeedMps: 5,
    startLat: startLat,
    startLng: startLng,
    createdAt: start,
  );
}

TripPoint _point(int id, double lat, double lng) {
  return TripPoint(
    id: id,
    tripId: 'trip-1',
    timestamp: DateTime.utc(2026, 1, 1, 10, 0, id),
    latitude: lat,
    longitude: lng,
    speedMps: 3.0,
    altitudeM: 50.0,
    accuracyM: 5.0,
  );
}

void main() {
  group('toJsonMap', () {
    test('has the correct shape and values', () {
      final trip = _trip();
      final points = [_point(0, 51.5, -0.1), _point(1, 51.6, -0.2)];

      final map = toJsonMap(trip, points);

      expect(map['distanceM'], 1000);
      expect(map['durationS'], 600);
      expect(map['movingDurationS'], 500);
      expect(map['stoppedDurationS'], 100);
      expect(map['averageSpeedMps'], 1.67);
      expect(map['maximumSpeedMps'], 5);
      expect(map['points'], hasLength(2));

      final point0 = map['points'][0] as Map<String, dynamic>;
      expect(point0['latitude'], 51.5);
      expect(point0['longitude'], -0.1);
      expect(point0['speedMps'], 3.0);
      expect(point0['altitudeM'], 50.0);
    });

    test('never includes trip.startLat/startLng/endLat/endLng — a trip '
        'whose stored coordinates sit inside a zone must not leak them '
        'even though only redacted points are passed in', () {
      final trip = _trip(startLat: 51.5000, startLng: -0.1000);

      final map = toJsonMap(trip, []);

      expect(map.containsKey('startLat'), isFalse);
      expect(map.containsKey('startLng'), isFalse);
      expect(map.containsKey('endLat'), isFalse);
      expect(map.containsKey('endLng'), isFalse);
      final encoded = jsonEncode(map);
      expect(encoded.contains('51.5'), isFalse);
    });

    test('round-trips through jsonEncode/jsonDecode', () {
      final trip = _trip();
      final points = [_point(0, 51.5, -0.1)];

      final decoded = jsonDecode(toJson(trip, points)) as Map<String, dynamic>;

      expect(decoded['distanceM'], 1000);
      expect((decoded['points'] as List), hasLength(1));
    });

    test('empty point list produces an empty points array', () {
      final map = toJsonMap(_trip(), []);
      expect(map['points'], isEmpty);
    });
  });
}
