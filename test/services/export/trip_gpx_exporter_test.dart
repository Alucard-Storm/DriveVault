import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/export/trip_gpx_exporter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

Trip _trip({double? startLat, double? startLng}) {
  final start = DateTime.utc(2026, 1, 1, 10);
  return Trip(
    id: 'trip-1',
    vehicleId: 'vehicle-1',
    startedAt: start,
    endedAt: start.add(const Duration(minutes: 10)),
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

TripPoint _point(int id, double lat, double lng, {double? altitudeM}) {
  return TripPoint(
    id: id,
    tripId: 'trip-1',
    timestamp: DateTime.utc(2026, 1, 1, 10, 0, id),
    latitude: lat,
    longitude: lng,
    altitudeM: altitudeM,
  );
}

void main() {
  group('toGpx', () {
    test('produces valid GPX 1.1 with correct structure and point count',
        () {
      final points = [
        _point(0, 51.50, -0.10, altitudeM: 12.5),
        _point(1, 51.51, -0.11, altitudeM: 13.0),
        _point(2, 51.52, -0.12),
      ];

      final gpx = toGpx(_trip(), points);
      final doc = XmlDocument.parse(gpx);

      final gpxEl = doc.rootElement;
      expect(gpxEl.name.local, 'gpx');
      expect(gpxEl.getAttribute('version'), '1.1');
      expect(gpxEl.getAttribute('creator'), 'DriveVault');
      expect(gpxEl.getAttribute('xmlns'),
          'http://www.topografix.com/GPX/1/1');

      final trkpts = doc.findAllElements('trkpt').toList();
      expect(trkpts, hasLength(3));
      expect(trkpts[0].getAttribute('lat'), '51.5');
      expect(trkpts[0].getAttribute('lon'), '-0.1');
    });

    test('ele comes before time inside trkpt, per the GPX 1.1 schema', () {
      final gpx = toGpx(_trip(), [_point(0, 51.5, -0.1, altitudeM: 100)]);
      final doc = XmlDocument.parse(gpx);
      final trkpt = doc.findAllElements('trkpt').first;

      final childNames =
          trkpt.childElements.map((e) => e.name.local).toList();
      expect(childNames, ['ele', 'time']);
    });

    test('omits ele when altitude is not available', () {
      final gpx = toGpx(_trip(), [_point(0, 51.5, -0.1)]);
      final doc = XmlDocument.parse(gpx);
      final trkpt = doc.findAllElements('trkpt').first;

      expect(trkpt.findElements('ele'), isEmpty);
      expect(trkpt.findElements('time'), isNotEmpty);
    });

    test('does not emit a speed element (not part of the GPX 1.1 schema)',
        () {
      final gpx = toGpx(_trip(), [_point(0, 51.5, -0.1)]);
      expect(gpx.contains('<speed'), isFalse);
    });

    test('timestamps are valid UTC ISO-8601', () {
      final gpx = toGpx(_trip(), [_point(0, 51.5, -0.1)]);
      final doc = XmlDocument.parse(gpx);
      final timeText = doc.findAllElements('time').first.innerText;

      final parsed = DateTime.parse(timeText);
      expect(parsed.isUtc, isTrue);
    });

    test(
        'a trip whose stored start coordinate sits inside a redacted zone '
        'does not leak that coordinate when only redacted points are passed',
        () {
      // Trip's raw start coordinate (never read by toGpx) differs from the
      // redacted point list passed in — simulating a zone-redacted export.
      final trip = _trip(startLat: 51.5000, startLng: -0.1000);
      final redactedPoints = [
        _point(0, 51.9999, -0.9999), // far from the raw start coordinate
      ];

      final gpx = toGpx(trip, redactedPoints);

      expect(gpx.contains('51.5'), isFalse);
      expect(gpx.contains('-0.1"'), isFalse);
    });

    test('empty point list produces a valid, empty track', () {
      final gpx = toGpx(_trip(), []);
      final doc = XmlDocument.parse(gpx);
      expect(doc.findAllElements('trkpt'), isEmpty);
    });
  });
}
