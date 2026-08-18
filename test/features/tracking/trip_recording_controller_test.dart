import 'package:drivevault/features/tracking/application/trip_recording_controller.dart';
import 'package:drivevault/features/tracking/application/trip_recording_state.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/gps/models/location_sample.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:drivevault/shared/providers/gps_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gps_service.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('TripRecordingController', () {
    late AppDatabase db;
    late FakeGpsService fakeGps;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.forTesting();
      fakeGps = FakeGpsService();
      container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        gpsServiceProvider.overrideWithValue(fakeGps),
      ]);
    });

    tearDown(() async {
      container.dispose();
      await fakeGps.close();
      await db.close();
    });

    test('start -> samples -> stop persists distance, speed, and moving time',
        () async {
      final controller =
          container.read(tripRecordingControllerProvider.notifier);

      await controller.start(vehicleId: 'vehicle-1');
      await _settle();

      expect(container.read(tripRecordingControllerProvider).isRecording,
          isTrue);
      final tripId = container.read(tripRecordingControllerProvider).tripId;
      expect(tripId, isNotNull);

      final t0 = DateTime(2026, 1, 1, 10, 0, 0);
      final points = [
        (lat: 51.5000, lng: -0.1000),
        (lat: 51.50045, lng: -0.1000),
        (lat: 51.5009, lng: -0.1000),
        (lat: 51.50135, lng: -0.1000),
      ];
      for (var i = 0; i < points.length; i++) {
        fakeGps.emit(LocationSample(
          timestamp: t0.add(Duration(seconds: 5 * i)),
          latitude: points[i].lat,
          longitude: points[i].lng,
          speedMps: 10,
          accuracyM: 5,
        ));
        await _settle();
      }

      final recordingState = container.read(tripRecordingControllerProvider);
      expect(recordingState.distanceM, closeTo(150, 1));
      expect(recordingState.maxSpeedMps, 10);
      expect(recordingState.movingDurationS, 15);

      await controller.stop();
      await _settle();

      final finalState = container.read(tripRecordingControllerProvider);
      expect(finalState.status, TripRecordingStatus.idle);
      expect(finalState.tripId, isNull);

      final saved = await db.tripDao.getTripById(tripId!);
      expect(saved, isNotNull);
      expect(saved!.endedAt, isNotNull);
      expect(saved.distanceM, closeTo(150, 1));
      expect(saved.movingDurationS, 15);
      expect(saved.maximumSpeedMps, 10);
      expect(saved.startLat, points.first.lat);
      expect(saved.startLng, points.first.lng);
      expect(saved.endLat, points.last.lat);
      expect(saved.endLng, points.last.lng);

      final storedPoints = await db.select(db.tripPoints).get();
      expect(storedPoints, hasLength(4));
    });
  });
}
