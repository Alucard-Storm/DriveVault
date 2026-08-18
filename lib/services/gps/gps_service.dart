import '../location/sampling_tier.dart';
import 'models/location_permission_result.dart';
import 'models/location_sample.dart';

/// Abstraction over the device's location APIs. [GeolocatorGpsService] is
/// the real implementation; tests substitute a fake implementation so trip
/// recording logic can be exercised without a device.
abstract class GpsService {
  /// Requests location permission, escalating to background ("always")
  /// permission when possible.
  Future<LocationPermissionResult> ensurePermission();

  Future<bool> isLocationServiceEnabled();

  /// Streams location fixes sampled according to [profile]. Callers switch
  /// to a new [SamplingProfile] by re-subscribing with a different profile.
  Stream<LocationSample> watch(SamplingProfile profile);
}
