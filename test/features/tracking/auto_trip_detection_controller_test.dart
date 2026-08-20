import 'package:drivevault/features/settings/application/settings_providers.dart';
import 'package:drivevault/features/tracking/application/auto_trip_detection_controller.dart';
import 'package:drivevault/features/tracking/application/auto_trip_detection_state.dart';
import 'package:drivevault/features/tracking/application/trip_recording_controller.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/gps/models/foreground_notice.dart';
import 'package:drivevault/services/gps/models/location_permission_result.dart';
import 'package:drivevault/services/gps/models/location_sample.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:drivevault/shared/providers/gps_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_gps_service.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

const _metersPerDegreeLat = 111320.0;
double _latOffsetForMeters(double meters) => meters / _metersPerDegreeLat;

LocationSample _sample(DateTime t, {required double lat, double? speedMps}) =>
    LocationSample(
      timestamp: t,
      latitude: lat,
      longitude: 0,
      speedMps: speedMps,
      accuracyM: 5,
    );

/// 11 samples, 5s apart, 5 m/s — crosses the 45s/225m start threshold on
/// the last one. Mirrors trip_detection_engine_test.dart's sequence.
List<LocationSample> _tripStartSequence(DateTime t0) => [
      for (var i = 0; i <= 9; i++)
        _sample(
          t0.add(Duration(seconds: 5 * i)),
          lat: _latOffsetForMeters(25.0 * i),
          speedMps: 5,
        ),
    ];

void main() {
  group('AutoTripDetectionController', () {
    late AppDatabase db;
    late FakeGpsService fakeGps;
    late ProviderContainer container;
    final t0 = DateTime(2026, 1, 1, 10, 0, 0);

    setUp(() {
      db = AppDatabase.forTesting();
      fakeGps = FakeGpsService();
      container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        gpsServiceProvider.overrideWithValue(fakeGps),
      ]);
      // Instantiates the controller and keeps it (and its internal
      // ref.listens on the settings/vehicle streams) alive for the test,
      // matching how AppShell activates it in the real app.
      container.listen(autoTripDetectionControllerProvider, (_, _) {});
      container.listen(tripRecordingControllerProvider, (_, _) {});
    });

    tearDown(() async {
      container.dispose();
      await fakeGps.close();
      await db.close();
    });

    test('setting OFF (default): the watcher never arms', () async {
      await _settle();
      expect(fakeGps.watchedProfiles, isEmpty);
    });

    test('no vehicle exists: the watcher never arms regardless of the '
        'setting', () async {
      await db.delete(db.vehicles).go();
      await container.read(setAutoTripDetectionEnabledProvider)(true);
      await _settle();

      expect(fakeGps.watchedProfiles, isEmpty);
    });

    test('setting ON: samples crossing the threshold auto-start a trip, '
        'tearing down the idle watch before recording begins', () async {
      await container.read(setAutoTripDetectionEnabledProvider)(true);
      await _settle();
      expect(fakeGps.watchedProfiles, hasLength(1)); // armed, idle-watching

      for (final sample in _tripStartSequence(t0)) {
        fakeGps.emit(sample);
        await _settle();
      }
      await pumpEventQueue();

      expect(container.read(tripRecordingControllerProvider).isRecording, isTrue);
      final trips = await db.select(db.trips).get();
      expect(trips, hasLength(1));

      // Idle-watch subscription torn down strictly before recording's own
      // — FakeGpsService only supports one active controller at a time, so
      // exactly two watch() calls (not overlapping) proves the handoff.
      expect(fakeGps.watchedProfiles, hasLength(2));
      expect(fakeGps.watchedNotices, [
        ForegroundNotice.watching,
        ForegroundNotice.recording,
      ]);
    });

    test('recording-phase auto-stop applies even to a manually-started '
        'trip when the setting is on', () async {
      await container.read(setAutoTripDetectionEnabledProvider)(true);
      await _settle();

      final vehicle = (await db.vehicleDao.getAllVehicles()).first;
      await container
          .read(tripRecordingControllerProvider.notifier)
          .start(vehicleId: vehicle.id);
      await _settle();
      final tripId = container.read(tripRecordingControllerProvider).tripId;
      expect(tripId, isNotNull);

      // TripDetectionEngine.tracking() starts in `tripping`, so a single
      // stationary sample begins the stop countdown immediately.
      fakeGps.emit(_sample(t0, lat: 0, speedMps: 0));
      await _settle();
      fakeGps.emit(_sample(
        t0.add(const Duration(seconds: 241)),
        lat: 0,
        speedMps: 0,
      ));
      await _settle();
      await pumpEventQueue();

      expect(container.read(tripRecordingControllerProvider).isRecording, isFalse);
      final saved = await db.tripDao.getTripById(tripId!);
      expect(saved!.endedAt, isNotNull);
    });

    test('a failed handoff (permission revoked right at trip start) '
        're-arms instead of going permanently dead', () async {
      await container.read(setAutoTripDetectionEnabledProvider)(true);
      await _settle();
      expect(fakeGps.watchedProfiles, hasLength(1));

      fakeGps.permissionResult = LocationPermissionResult.denied;

      for (final sample in _tripStartSequence(t0)) {
        fakeGps.emit(sample);
        await _settle();
      }
      await pumpEventQueue();

      expect(container.read(tripRecordingControllerProvider).isRecording, isFalse);
      expect(container.read(autoTripDetectionControllerProvider).status,
          AutoTripDetectionStatus.error);
      // Re-armed: a second idle-watch subscription was started after the
      // failed handoff, rather than the watcher going dead.
      expect(fakeGps.watchedProfiles, hasLength(2));

      // Prove it's genuinely usable again, not just superficially re-armed.
      fakeGps.permissionResult = LocationPermissionResult.always;
      for (final sample in _tripStartSequence(
        t0.add(const Duration(minutes: 10)),
      )) {
        fakeGps.emit(sample);
        await _settle();
      }
      await pumpEventQueue();

      expect(container.read(tripRecordingControllerProvider).isRecording, isTrue);
    });

    test('after any stop (including a manual one) the watcher enters a '
        'cooldown rather than re-arming immediately', () async {
      await container.read(setAutoTripDetectionEnabledProvider)(true);
      await _settle();

      final vehicle = (await db.vehicleDao.getAllVehicles()).first;
      await container
          .read(tripRecordingControllerProvider.notifier)
          .start(vehicleId: vehicle.id);
      await _settle();

      await container.read(tripRecordingControllerProvider.notifier).stop();
      await pumpEventQueue();

      final state = container.read(autoTripDetectionControllerProvider);
      expect(state.status, AutoTripDetectionStatus.cooldown);
      expect(state.cooldownUntil, isNotNull);
      final remaining = state.cooldownUntil!.difference(DateTime.now());
      expect(remaining.inSeconds, greaterThan(60));
      expect(remaining.inSeconds, lessThanOrEqualTo(120));

      final profileCountAtCooldown = fakeGps.watchedProfiles.length;
      await pumpEventQueue();
      expect(fakeGps.watchedProfiles, hasLength(profileCountAtCooldown));
    });
  });
}
