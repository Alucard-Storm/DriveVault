import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/export/trip_csv_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip({double? startLat, double? startLng}) {
  final start = DateTime.utc(2026, 1, 1, 10);
  return Trip(
    id: 'trip-1',
    vehicleId: 'vehicle-1',
    startedAt: start,
    distanceM: 1000,
    durationS: 600,
    movingDurationS: 600,
    stoppedDurationS: 0,
    averageSpeedMps: 1.67,
    maximumSpeedMps: 5,
    startLat: startLat,
    startLng: startLng,
    createdAt: start,
  );
}

TripPoint _point(int id, double lat, double lng,
    {double? speedMps, double? altitudeM, double? accuracyM}) {
  return TripPoint(
    id: id,
    tripId: 'trip-1',
    timestamp: DateTime.utc(2026, 1, 1, 10, 0, id),
    latitude: lat,
    longitude: lng,
    speedMps: speedMps,
    altitudeM: altitudeM,
    accuracyM: accuracyM,
  );
}

void main() {
  group('toCsv', () {
    test('header row matches the documented columns', () {
      final csv = toCsv(_trip(), []);
      final lines = csv.trim().split('\n');
      expect(lines.first,
          'timestamp,latitude,longitude,speed_mps,altitude_m,accuracy_m');
    });

    test('row count equals point count + 1 header row', () {
      final points = [
        _point(0, 51.5, -0.1),
        _point(1, 51.6, -0.2),
        _point(2, 51.7, -0.3),
      ];

      final csv = toCsv(_trip(), points);
      final lines = csv.trim().split('\n');

      expect(lines, hasLength(4)); // header + 3 rows
    });

    test('field values and order are correct', () {
      final point = _point(0, 51.5, -0.1,
          speedMps: 3.0, altitudeM: 50.0, accuracyM: 5.0);

      final csv = toCsv(_trip(), [point]);
      final dataRow = csv.trim().split('\n')[1];
      final fields = dataRow.split(',');

      expect(fields[0], point.timestamp.toUtc().toIso8601String());
      expect(fields[1], '51.5');
      expect(fields[2], '-0.1');
      expect(fields[3], '3.0');
      expect(fields[4], '50.0');
      expect(fields[5], '5.0');
    });

    test('null speed/altitude/accuracy produce empty fields, not "null"',
        () {
      final csv = toCsv(_trip(), [_point(0, 51.5, -0.1)]);
      final dataRow = csv.trim().split('\n')[1];

      expect(dataRow, '${_point(0, 51.5, -0.1).timestamp.toUtc().toIso8601String()},51.5,-0.1,,,');
      expect(dataRow.contains('null'), isFalse);
    });

    test('empty point list produces only the header row', () {
      final csv = toCsv(_trip(), []);
      expect(csv.trim().split('\n'), hasLength(1));
    });
  });
}
