import 'package:drivevault/core/utils/geo_utils.dart';
import 'package:drivevault/services/gps/models/location_sample.dart';
import 'package:drivevault/services/location/trip_recording_engine.dart';
import 'package:flutter_test/flutter_test.dart';

LocationSample _sample({
  required DateTime timestamp,
  required double lat,
  required double lng,
  double? speedMps,
  double? accuracyM,
}) {
  return LocationSample(
    timestamp: timestamp,
    latitude: lat,
    longitude: lng,
    speedMps: speedMps,
    accuracyM: accuracyM,
  );
}

void main() {
  group('TripRecordingEngine', () {
    test('accumulates distance along a straight line matching haversine sum',
        () {
      final engine = TripRecordingEngine();
      final t0 = DateTime(2026, 1, 1, 10, 0, 0);

      // Four points walking north, ~50m apart, 5s apart (~10 m/s).
      final points = [
        (lat: 51.5000, lng: -0.1000),
        (lat: 51.50045, lng: -0.1000),
        (lat: 51.5009, lng: -0.1000),
        (lat: 51.50135, lng: -0.1000),
      ];

      double expectedDistance = 0;
      LocationSample? previous;
      for (var i = 0; i < points.length; i++) {
        final sample = _sample(
          timestamp: t0.add(Duration(seconds: 5 * i)),
          lat: points[i].lat,
          lng: points[i].lng,
          speedMps: 10,
          accuracyM: 5,
        );
        if (previous != null) {
          expectedDistance += haversineDistanceMeters(
            lat1: previous.latitude,
            lng1: previous.longitude,
            lat2: sample.latitude,
            lng2: sample.longitude,
          );
        }
        final accepted = engine.addSample(sample);
        expect(accepted, isTrue);
        previous = sample;
      }

      expect(engine.distanceM, closeTo(expectedDistance, 0.001));
      expect(engine.maxSpeedMps, 10);
      expect(engine.movingDurationS, 15); // 3 intervals of 5s, all "moving"
      expect(engine.stoppedDurationS, 0);
    });

    test('stationary jitter cluster adds ~0 distance', () {
      final engine = TripRecordingEngine();
      final t0 = DateTime(2026, 1, 1, 10, 0, 0);
      const baseLat = 51.5000;
      const baseLng = -0.1000;

      // Sub-meter jitter around a fixed point, well under the 2m
      // meaningful-move threshold.
      final jitters = [0.0, 0.000002, -0.000001, 0.000001, 0.0];
      for (var i = 0; i < jitters.length; i++) {
        engine.addSample(_sample(
          timestamp: t0.add(Duration(seconds: 10 * i)),
          lat: baseLat + jitters[i],
          lng: baseLng,
          speedMps: 0,
          accuracyM: 5,
        ));
      }

      expect(engine.distanceM, closeTo(0, 0.5));
      expect(engine.stoppedDurationS, 40); // 4 intervals of 10s, all stopped
      expect(engine.movingDurationS, 0);
    });

    test('rejects a low-accuracy fix and leaves state unchanged', () {
      final engine = TripRecordingEngine();
      final t0 = DateTime(2026, 1, 1, 10, 0, 0);

      engine.addSample(_sample(
          timestamp: t0, lat: 51.5, lng: -0.1, speedMps: 5, accuracyM: 5));
      final distanceBefore = engine.distanceM;

      final accepted = engine.addSample(_sample(
        timestamp: t0.add(const Duration(seconds: 5)),
        lat: 51.5010, // ~110m away — would normally count
        lng: -0.1,
        speedMps: 5,
        accuracyM: 50, // worse than the 25m threshold
      ));

      expect(accepted, isFalse);
      expect(engine.distanceM, distanceBefore);
    });

    test('rejects an implausible position jump (GPS glitch)', () {
      final engine = TripRecordingEngine();
      final t0 = DateTime(2026, 1, 1, 10, 0, 0);

      engine.addSample(_sample(
          timestamp: t0, lat: 51.5, lng: -0.1, speedMps: 5, accuracyM: 5));
      final distanceBefore = engine.distanceM;

      // ~1km jump in 1 second implies ~1000 m/s — far above plausible.
      final accepted = engine.addSample(_sample(
        timestamp: t0.add(const Duration(seconds: 1)),
        lat: 51.509,
        lng: -0.1,
        speedMps: 5,
        accuracyM: 5,
      ));

      expect(accepted, isFalse);
      expect(engine.distanceM, distanceBefore);
    });

    test('clamps an implausible reported speed out of max-speed tracking',
        () {
      final engine = TripRecordingEngine();
      final t0 = DateTime(2026, 1, 1, 10, 0, 0);

      engine.addSample(_sample(
          timestamp: t0, lat: 51.5, lng: -0.1, speedMps: 20, accuracyM: 5));
      engine.addSample(_sample(
        timestamp: t0.add(const Duration(seconds: 1)),
        lat: 51.50001,
        lng: -0.1,
        speedMps: 200, // implausible outlier
        accuracyM: 5,
      ));

      expect(engine.maxSpeedMps, 20);
    });
  });
}
