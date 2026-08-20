import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../settings/presentation/settings_screen.dart';
import '../application/vehicle_providers.dart';

class VehicleScreen extends ConsumerWidget {
  const VehicleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicle = ref.watch(primaryVehicleProvider);
    final summary = ref.watch(vehicleLifetimeSummaryProvider);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          title: const Text('My Vehicles'),
          floating: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              vehicle.when(
                data: (v) {
                  if (v == null) {
                    return const Text('No vehicle yet',
                        style: TextStyle(color: AppColors.onSurfaceMuted));
                  }
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.directions_car,
                                  color: AppColors.accent, size: 40),
                              const SizedBox(width: 16),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(v.name,
                                      style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w600)),
                                  Text('${v.year}',
                                      style: const TextStyle(
                                          color: AppColors.onSurfaceMuted)),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          const SectionHeader('Lifetime Stats'),
                          summary.when(
                            data: (s) => Row(
                              children: [
                                Expanded(
                                  child: StatTile(
                                      label: 'Total Distance',
                                      value: formatDistanceKm(
                                          s.totalDistanceM)),
                                ),
                                Expanded(
                                  child: StatTile(
                                      label: 'Trips',
                                      value: '${s.tripCount}'),
                                ),
                              ],
                            ),
                            loading: () => const CircularProgressIndicator(),
                            error: (e, _) => Text('$e'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Could not load vehicle: $e'),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}
