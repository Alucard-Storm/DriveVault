import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;

import '../../../services/maps/driven_lines.dart';
import '../../../services/gps/models/location_permission_result.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/providers/gps_provider.dart';
import '../../trips/application/trip_history_providers.dart';

/// Watches trips and privacy zones so the map is never stale when reopened.
final drivenLinesProvider = FutureProvider.autoDispose<List<List<LatLng>>>((
  ref,
) async {
  final trips = await ref.watch(tripHistoryProvider.future);
  final zones = await ref.watch(privacyZonesProvider.future);
  final points = await ref.watch(tripDaoProvider).getAllTripPoints();
  return drivenLines(trips, points, zones);
});

/// Whether the map may show the live position. Asks for permission if needed.
final roadMapLocationProvider = FutureProvider.autoDispose<bool>((ref) async {
  final result = await ref.watch(gpsServiceProvider).ensurePermission();
  return result != LocationPermissionResult.denied;
});
