import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/analytics/route_insight_engine.dart';
import '../../../services/database/app_database.dart';
import '../../../services/privacy/privacy_zone_engine.dart';
import '../../trips/application/trip_history_providers.dart';
import '../application/route_insight_providers.dart';

/// A privacy zone's name if the point falls inside one, else a plain
/// placeholder — there's no reverse-geocoding in this app, so a non-zone
/// endpoint has no better label than its raw coordinates.
///
/// Substitute-not-exclude, by design: clustering itself runs on raw
/// coordinates (100% local computation, no network/export involved), but
/// this screen never displays a raw lat/lng for an endpoint a privacy zone
/// covers — only the zone's name. Excluding those routes outright would
/// hide the single most useful insight this screen can show: the home
/// ↔ work commute, which is definitionally what a privacy zone marks.
String _labelForEndpoint(double lat, double lng, List<PrivacyZone> zones) {
  final zone = zoneContaining(lat, lng, zones);
  return zone?.name ?? 'Unnamed location';
}

class RouteInsightsScreen extends ConsumerWidget {
  const RouteInsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clusters = ref.watch(frequentRouteClustersProvider);
    final zones = ref.watch(privacyZonesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Frequent Routes')),
      body: clusters.when(
        data: (list) {
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No frequent routes yet — drive the same route a few '
                  'times and it will show up here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.onSurfaceMuted),
                ),
              ),
            );
          }
          return zones.when(
            data: (zoneList) => ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              itemBuilder: (context, index) =>
                  _RouteClusterCard(cluster: list[index], zones: zoneList),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            // Privacy zones failing to load must not fall back to showing
            // raw coordinates — block the list rather than risk a leak.
            error: (e, _) =>
                Center(child: Text('Could not load privacy zones: $e')),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load routes: $e')),
      ),
    );
  }
}

class _RouteClusterCard extends StatelessWidget {
  const _RouteClusterCard({required this.cluster, required this.zones});

  final RouteCluster cluster;
  final List<PrivacyZone> zones;

  @override
  Widget build(BuildContext context) {
    final startLabel =
        _labelForEndpoint(cluster.repStartLat, cluster.repStartLng, zones);
    final endLabel =
        _labelForEndpoint(cluster.repEndLat, cluster.repEndLng, zones);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$startLabel → $endLabel',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                Text('${cluster.frequency}×',
                    style: const TextStyle(color: AppColors.accent)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Average ${formatDuration(cluster.averageDurationS.round())} · '
              'Fastest ${formatDuration(cluster.fastestTrip.durationS)} · '
              'Slowest ${formatDuration(cluster.slowestTrip.durationS)}',
              style: const TextStyle(
                  fontSize: 13, color: AppColors.onSurfaceMuted),
            ),
          ],
        ),
      ),
    );
  }
}
