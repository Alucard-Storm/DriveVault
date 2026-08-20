import 'dart:async';

import 'package:drivevault/services/gps/gps_service.dart';
import 'package:drivevault/services/gps/models/foreground_notice.dart';
import 'package:drivevault/services/gps/models/location_permission_result.dart';
import 'package:drivevault/services/gps/models/location_sample.dart';
import 'package:drivevault/services/location/sampling_tier.dart';

/// Hand-rolled fake (not mocktail) so the test can manually pump samples
/// through a controllable stream — simpler and more reliable than stubbing
/// a Stream-returning method.
class FakeGpsService implements GpsService {
  FakeGpsService({
    this.permissionResult = LocationPermissionResult.always,
    this.serviceEnabled = true,
  });

  /// Mutable (not `final`) so a test can flip it mid-scenario — e.g. to
  /// simulate permission being revoked exactly at an auto-detect hand-off.
  LocationPermissionResult permissionResult;
  final bool serviceEnabled;

  final List<SamplingProfile> watchedProfiles = [];
  final List<ForegroundNotice?> watchedNotices = [];
  StreamController<LocationSample>? _controller;

  @override
  Future<LocationPermissionResult> ensurePermission() async =>
      permissionResult;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Stream<LocationSample> watch(SamplingProfile profile, {ForegroundNotice? notice}) {
    watchedProfiles.add(profile);
    watchedNotices.add(notice);
    _controller?.close();
    final controller = StreamController<LocationSample>.broadcast();
    _controller = controller;
    return controller.stream;
  }

  /// Pushes a sample into whichever stream is currently subscribed.
  void emit(LocationSample sample) {
    _controller?.add(sample);
  }

  Future<void> close() async {
    await _controller?.close();
  }
}
