import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/gps/geolocator_gps_service.dart';
import '../../services/gps/gps_service.dart';

/// The active [GpsService]. Overridden with a fake implementation in tests
/// so trip recording can be exercised without a device.
final gpsServiceProvider = Provider<GpsService>((ref) => GeolocatorGpsService());
