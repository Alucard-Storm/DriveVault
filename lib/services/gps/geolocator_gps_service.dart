import 'dart:io';

import 'package:geolocator/geolocator.dart';

import '../location/sampling_tier.dart';
import 'gps_service.dart';
import 'models/foreground_notice.dart';
import 'models/location_permission_result.dart';
import 'models/location_sample.dart';

class GeolocatorGpsService implements GpsService {
  @override
  Future<LocationPermissionResult> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationPermissionResult.denied;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return LocationPermissionResult.denied;
    }

    return permission == LocationPermission.always
        ? LocationPermissionResult.always
        : LocationPermissionResult.whileInUse;
  }

  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Stream<LocationSample> watch(SamplingProfile profile, {ForegroundNotice? notice}) {
    return Geolocator.getPositionStream(
      locationSettings: _locationSettingsFor(profile, notice ?? ForegroundNotice.recording),
    ).map(_toLocationSample);
  }

  LocationSettings _locationSettingsFor(
    SamplingProfile profile,
    ForegroundNotice notice,
  ) {
    final accuracy = switch (profile.accuracy) {
      LocationAccuracyLevel.medium => LocationAccuracy.medium,
      LocationAccuracyLevel.high => LocationAccuracy.high,
    };

    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: accuracy,
        distanceFilter: profile.distanceFilterM,
        intervalDuration: profile.interval,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: notice.title,
          notificationText: notice.text,
          setOngoing: true,
        ),
      );
    }

    if (Platform.isIOS || Platform.isMacOS) {
      return AppleSettings(
        accuracy: accuracy,
        distanceFilter: profile.distanceFilterM,
        activityType: ActivityType.automotiveNavigation,
        pauseLocationUpdatesAutomatically: false,
        showBackgroundLocationIndicator: true,
        allowBackgroundLocationUpdates: true,
      );
    }

    return LocationSettings(
      accuracy: accuracy,
      distanceFilter: profile.distanceFilterM,
    );
  }

  LocationSample _toLocationSample(Position position) {
    return LocationSample(
      timestamp: position.timestamp,
      latitude: position.latitude,
      longitude: position.longitude,
      speedMps: position.speed,
      altitudeM: position.altitude,
      accuracyM: position.accuracy,
    );
  }
}
