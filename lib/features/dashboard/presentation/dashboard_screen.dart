import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/database/daos/trip_dao.dart';
import '../../../shared/widgets/app_shell.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../map/presentation/road_map_screen.dart';
import '../../trips/presentation/trip_detail_screen.dart';
import '../../vehicles/application/vehicle_providers.dart';
import '../application/dashboard_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(dashboardSummaryProvider);
    final vehicle = ref.watch(activeVehicleProvider);
    final recentTrips = ref.watch(recentTripsProvider);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          title: const Text('DriveVault'),
          floating: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.map_outlined),
              tooltip: 'My Roads',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RoadMapScreen()),
              ),
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              ElevatedButton.icon(
                onPressed: () =>
                    ref.read(selectedTabIndexProvider.notifier).state = 1,
                icon: const Icon(Icons.navigation),
                label: const Text('Start Trip'),
              ),
              const SizedBox(height: 24),
              summaries.when(
                data: (s) => Row(
                  children: [
                    Expanded(child: _SummaryCard(title: 'Today', summary: s.today)),
                    const SizedBox(width: 12),
                    Expanded(
                        child:
                            _SummaryCard(title: 'This Month', summary: s.thisMonth)),
                  ],
                ),
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Could not load summary: $e'),
              ),
              const SizedBox(height: 24),
              vehicle.when(
                data: (v) => v == null
                    ? const SizedBox.shrink()
                    : Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const Icon(Icons.directions_car,
                                  color: AppColors.accent, size: 32),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(v.name,
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600)),
                                  Text('${v.year}',
                                      style: const TextStyle(
                                          color: AppColors.onSurfaceMuted)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                loading: () => const SizedBox.shrink(),
                error: (e, _) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 24),
              const SectionHeader('Recent Trips'),
              recentTrips.when(
                data: (trips) => trips.isEmpty
                    ? const Text('No trips yet — start your first drive.',
                        style: TextStyle(color: AppColors.onSurfaceMuted))
                    : Column(
                        children: [
                          for (final trip in trips)
                            Card(
                              child: ListTile(
                                title: Text(formatDistanceKm(trip.distanceM)),
                                subtitle: Text(
                                    '${trip.startedAt.day}/${trip.startedAt.month}/${trip.startedAt.year}'),
                                trailing:
                                    Text(formatDuration(trip.durationS)),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        TripDetailScreen(tripId: trip.id),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Could not load trips: $e'),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.title, required this.summary});

  final String title;
  final TripSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title),
            StatTile(
                label: 'Distance',
                value: formatDistanceKm(summary.totalDistanceM)),
            const SizedBox(height: 8),
            StatTile(
                label: 'Time', value: formatDuration(summary.totalDurationS)),
            const SizedBox(height: 8),
            StatTile(label: 'Trips', value: '${summary.tripCount}'),
          ],
        ),
      ),
    );
  }
}
