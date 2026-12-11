import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng, LatLngBounds;

import '../../../services/gps/models/location_permission_result.dart';
import '../../../services/maps/driven_lines.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/providers/gps_provider.dart';
import '../../trips/application/trip_history_providers.dart';

/// How far back the road map looks. A shorter period loads far fewer points.
enum RoadPeriod {
  today('Today'),
  week('Week'),
  year('Year'),
  lifetime('Lifetime');

  const RoadPeriod(this.label);

  final String label;

  /// The earliest time included, or null for everything.
  DateTime? since(DateTime now) => switch (this) {
        RoadPeriod.today => DateTime(now.year, now.month, now.day),
        RoadPeriod.week => now.subtract(const Duration(days: 7)),
        RoadPeriod.year => DateTime(now.year),
        RoadPeriod.lifetime => null,
      };
}

final roadMapPeriodProvider =
    StateProvider.autoDispose<RoadPeriod>((ref) => RoadPeriod.week);

/// The area whose roads are loaded: what the map shows plus a margin, so small
/// pans need no new query. Null until the map first reports its view.
final roadMapLoadedAreaProvider =
    StateProvider.autoDispose<LatLngBounds?>((ref) => null);

/// Roads driven inside the loaded area. Watches trips and privacy zones so it
/// is never stale when reopened.
final drivenLinesProvider = FutureProvider.autoDispose<List<DrivenLine>>((
  ref,
) async {
  final area = ref.watch(roadMapLoadedAreaProvider);
  final period = ref.watch(roadMapPeriodProvider);
  if (area == null) return const [];
  final clock = Stopwatch()..start();
  final trips = await ref.watch(tripHistoryProvider.future);
  final zones = await ref.watch(privacyZonesProvider.future);
  final points = await ref
      .watch(tripDaoProvider)
      .getPointsInBounds(
        south: area.southwest.latitude,
        west: area.southwest.longitude,
        north: area.northeast.latitude,
        east: area.northeast.longitude,
        since: period.since(DateTime.now()),
      );
  final tQuery = clock.elapsedMilliseconds;
  final lines = drivenLines(trips, points, zones);
  // TEMPORARY timing
  debugPrint('PERF load points=${points.length} lines=${lines.length} '
      'query=${tQuery}ms build=${clock.elapsedMilliseconds - tQuery}ms');
  return lines;
});

/// Where to open the map when there's no live position: the latest trip's start.
final roadMapStartProvider = FutureProvider.autoDispose<LatLng?>((ref) async {
  final trips = await ref.watch(tripHistoryProvider.future); // newest first
  for (final t in trips) {
    if (t.startLat != null && t.startLng != null) {
      return LatLng(t.startLat!, t.startLng!);
    }
  }
  return null;
});

/// Whether the map may show the live position. Asks for permission if needed.
final roadMapLocationProvider = FutureProvider.autoDispose<bool>((ref) async {
  final result = await ref.watch(gpsServiceProvider).ensurePermission();
  return result != LocationPermissionResult.denied;
});
