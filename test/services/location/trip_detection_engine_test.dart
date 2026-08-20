import 'package:drivevault/services/gps/models/location_sample.dart';
import 'package:drivevault/services/location/trip_detection_engine.dart';
import 'package:flutter_test/flutter_test.dart';

// ~25m per 5s step at 5 m/s, expressed as a latitude delta so cumulative
// displacement is straightforward to reason about.
const _metersPerDegreeLat = 111320.0;
double _latOffsetForMeters(double meters) => meters / _metersPerDegreeLat;

LocationSample _sample(
  DateTime t, {
  required double lat,
  double? speedMps,
  double? accuracyM,
}) =>
    LocationSample(
      timestamp: t,
      latitude: lat,
      longitude: 0,
      speedMps: speedMps,
      accuracyM: accuracyM ?? 5,
    );

void main() {
  group('TripDetectionEngine', () {
    final t0 = DateTime(2026, 1, 1, 10, 0, 0);

    test('sustained speed + displacement for the full duration fires '
        'tripStarted', () {
      final engine = TripDetectionEngine();
      final events = <TripDetectionEvent>[];

      // 11 samples, 5s apart, 5 m/s (25m/step) — 45s/225m by the last one.
      for (var i = 0; i <= 9; i++) {
        final lat = _latOffsetForMeters(25.0 * i);
        events.add(engine.addSample(
          _sample(t0.add(Duration(seconds: 5 * i)), lat: lat, speedMps: 5),
        ));
      }

      expect(events.where((e) => e == TripDetectionEvent.tripStarted),
          hasLength(1));
      expect(events.last, TripDetectionEvent.tripStarted);
      expect(engine.state, TripDetectionState.tripping);
    });

    test('sustained speed but zero displacement (GPS drift) never starts '
        'a trip', () {
      final engine = TripDetectionEngine();
      final events = <TripDetectionEvent>[];

      for (var i = 0; i <= 7; i++) {
        events.add(engine.addSample(
          _sample(t0.add(Duration(seconds: 10 * i)), lat: 0, speedMps: 5),
        ));
      }

      expect(events, everyElement(TripDetectionEvent.none));
      expect(engine.state, isNot(TripDetectionState.tripping));
    });

    test('a burst shorter than kTripStartMinDuration does not start a trip',
        () {
      final engine = TripDetectionEngine();

      final e1 = engine.addSample(_sample(t0, lat: 0, speedMps: 5));
      final e2 = engine.addSample(_sample(
        t0.add(const Duration(seconds: 10)),
        lat: _latOffsetForMeters(50),
        speedMps: 5,
      ));

      expect(e1, TripDetectionEvent.none);
      expect(e2, TripDetectionEvent.none);
      expect(engine.state, TripDetectionState.candidateStart);
    });

    test('a 90s stop while tripping does not end the trip (traffic light)',
        () {
      final engine = TripDetectionEngine();
      for (var i = 0; i <= 9; i++) {
        final lat = _latOffsetForMeters(25.0 * i);
        engine.addSample(
          _sample(t0.add(Duration(seconds: 5 * i)), lat: lat, speedMps: 5),
        );
      }
      expect(engine.state, TripDetectionState.tripping);
      final tripStartedAt = t0.add(const Duration(seconds: 45));

      final stopEvent = engine.addSample(_sample(
        tripStartedAt.add(const Duration(seconds: 30)),
        lat: _latOffsetForMeters(225),
        speedMps: 0,
      ));
      expect(stopEvent, TripDetectionEvent.none);
      expect(engine.state, TripDetectionState.candidateStop);

      final resumeEvent = engine.addSample(_sample(
        tripStartedAt.add(const Duration(seconds: 120)), // 90s stop
        lat: _latOffsetForMeters(225),
        speedMps: 5,
      ));
      expect(resumeEvent, TripDetectionEvent.none);
      expect(engine.state, TripDetectionState.tripping);
    });

    test('a stop of kTripEndMinDuration or longer fires tripEnded', () {
      final engine = TripDetectionEngine();
      for (var i = 0; i <= 9; i++) {
        final lat = _latOffsetForMeters(25.0 * i);
        engine.addSample(
          _sample(t0.add(Duration(seconds: 5 * i)), lat: lat, speedMps: 5),
        );
      }
      final tripStartedAt = t0.add(const Duration(seconds: 45));

      engine.addSample(_sample(
        tripStartedAt.add(const Duration(seconds: 30)),
        lat: _latOffsetForMeters(225),
        speedMps: 0,
      ));
      expect(engine.state, TripDetectionState.candidateStop);

      final endEvent = engine.addSample(_sample(
        tripStartedAt.add(const Duration(seconds: 30 + 241)),
        lat: _latOffsetForMeters(225),
        speedMps: 0,
      ));

      expect(endEvent, TripDetectionEvent.tripEnded);
      expect(engine.state, TripDetectionState.idle);
    });

    test('a low-accuracy sample mid-sequence is ignored without disturbing '
        'state', () {
      final engine = TripDetectionEngine();

      // Reach candidateStart with 20s / 100m elapsed toward the 45s/100m
      // threshold.
      for (var i = 0; i <= 4; i++) {
        final lat = _latOffsetForMeters(25.0 * i);
        engine.addSample(
          _sample(t0.add(Duration(seconds: 5 * i)), lat: lat, speedMps: 5),
        );
      }
      expect(engine.state, TripDetectionState.candidateStart);

      // A noisy fix arrives — wildly implausible speed, but low accuracy,
      // so it must be rejected outright rather than resetting the anchor.
      final noisyEvent = engine.addSample(_sample(
        t0.add(const Duration(seconds: 22)),
        lat: _latOffsetForMeters(5000),
        speedMps: 999,
        accuracyM: 999,
      ));
      expect(noisyEvent, TripDetectionEvent.none);
      expect(engine.state, TripDetectionState.candidateStart);

      // Continuing the original, good sequence still reaches tripStarted
      // at the same 45s/225m mark — proof the noisy sample never touched
      // the anchor or the last-known-good sample.
      TripDetectionEvent? lastEvent;
      for (var i = 5; i <= 9; i++) {
        final lat = _latOffsetForMeters(25.0 * i);
        lastEvent = engine.addSample(
          _sample(t0.add(Duration(seconds: 5 * i)), lat: lat, speedMps: 5),
        );
      }

      expect(lastEvent, TripDetectionEvent.tripStarted);
      expect(engine.state, TripDetectionState.tripping);
    });
  });

  group('TripDetectionEngine.tracking', () {
    final t0 = DateTime(2026, 1, 1, 10, 0, 0);

    test('starts directly in tripping, skipping the candidateStart warm-up',
        () {
      final engine = TripDetectionEngine.tracking();
      expect(engine.state, TripDetectionState.tripping);
    });

    test('a single stationary sample immediately enters candidateStop, and '
        'tripEnded fires after kTripEndMinDuration with no prior warm-up',
        () {
      final engine = TripDetectionEngine.tracking();

      final firstStopEvent =
          engine.addSample(_sample(t0, lat: 0, speedMps: 0));
      expect(firstStopEvent, TripDetectionEvent.none);
      expect(engine.state, TripDetectionState.candidateStop);

      final endEvent = engine.addSample(_sample(
        t0.add(const Duration(seconds: 241)),
        lat: 0,
        speedMps: 0,
      ));

      expect(endEvent, TripDetectionEvent.tripEnded);
      expect(engine.state, TripDetectionState.idle);
    });
  });

  group('TripDetectionEngine maxAcceptableAccuracyM', () {
    final t0 = DateTime(2026, 1, 1, 10, 0, 0);

    test('a sample between the default and a looser custom threshold is '
        'rejected by default but accepted with the looser value', () {
      final defaultEngine = TripDetectionEngine();
      final looseEngine = TripDetectionEngine(maxAcceptableAccuracyM: 50);

      final sample =
          _sample(t0, lat: 0, speedMps: 5, accuracyM: 40); // between 25 and 50

      final defaultEvent = defaultEngine.addSample(sample);
      final looseEvent = looseEngine.addSample(sample);

      expect(defaultEvent, TripDetectionEvent.none);
      expect(defaultEngine.state, TripDetectionState.idle);

      expect(looseEvent, TripDetectionEvent.none); // not started yet either
      expect(looseEngine.state, TripDetectionState.candidateStart);
    });
  });
}
