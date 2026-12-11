import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../settings/presentation/settings_screen.dart';
import '../application/fuel_providers.dart';
import '../application/odometer_providers.dart';
import '../application/vehicle_providers.dart';
import 'add_vehicle_screen.dart';
import 'fuel_log_screen.dart';
import 'maintenance_screen.dart';
import 'vehicle_switcher_sheet.dart';

class VehicleScreen extends ConsumerWidget {
  const VehicleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicle = ref.watch(activeVehicleProvider);
    final vehicleCount = ref.watch(vehicleListProvider).value?.length ?? 1;
    final summary = ref.watch(vehicleLifetimeSummaryProvider);
    final odometer = ref.watch(currentOdometerProvider);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          title: const Text('My Vehicles'),
          floating: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Add Vehicle',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddVehicleScreen()),
              ),
            ),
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
              if (vehicleCount > 1) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('$vehicleCount vehicles',
                        style:
                            const TextStyle(color: AppColors.onSurfaceMuted)),
                    TextButton.icon(
                      onPressed: () => showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const VehicleSwitcherSheet(),
                      ),
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Switch'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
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
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: odometer.when(
                                  data: (m) => StatTile(
                                    label: 'Odometer',
                                    value: m == null
                                        ? 'Not set'
                                        : formatDistanceKm(m),
                                  ),
                                  loading: () => const StatTile(
                                      label: 'Odometer', value: '…'),
                                  error: (e, _) => const StatTile(
                                      label: 'Odometer', value: '—'),
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    _showUpdateOdometerDialog(context, ref, v.id),
                                child: const Text('Update'),
                              ),
                            ],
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
              const SizedBox(height: 16),
              const _RunningCostCard(),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.local_gas_station_outlined,
                      color: AppColors.accent),
                  title: const Text('Fuel Log'),
                  subtitle: const Text('Track fill-ups and fuel economy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const FuelLogScreen()),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading:
                      const Icon(Icons.build_outlined, color: AppColors.accent),
                  title: const Text('Maintenance'),
                  subtitle: const Text('Service history and reminders'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MaintenanceScreen()),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }

  Future<void> _showUpdateOdometerDialog(
    BuildContext context,
    WidgetRef ref,
    String vehicleId,
  ) async {
    final controller = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Odometer'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Current odometer (km)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;

    final odometerKm = double.tryParse(controller.text);
    if (odometerKm == null) return;

    await ref.read(odometerDaoProvider).insertReading(
          OdometerReadingsCompanion.insert(
            id: const Uuid().v4(),
            vehicleId: vehicleId,
            recordedAt: DateTime.now(),
            odometerM: odometerKm * 1000,
          ),
        );
  }
}

/// Cost per km from the fuel log and service records; hidden until the fuel
/// log covers a stretch of road.
class _RunningCostCard extends ConsumerWidget {
  const _RunningCostCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cost = ref.watch(runningCostProvider).value;
    if (cost == null) return const SizedBox.shrink();

    String perKm(double? v) => v == null ? '—' : '₹${v.toStringAsFixed(2)}';
    final fmt = DateFormat.yMMMd();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader('Running cost'),
              Row(
                children: [
                  Expanded(
                      child: StatTile(label: 'Per km', value: perKm(cost.perKm))),
                  Expanded(
                      child: StatTile(label: 'Fuel', value: perKm(cost.fuelPerKm))),
                  Expanded(
                      child: StatTile(
                          label: 'Service', value: perKm(cost.servicePerKm))),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${formatDistanceKm(cost.spanDistanceM)} between '
                '${fmt.format(cost.from)} and ${fmt.format(cost.to)}, '
                'from your fuel log',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.onSurfaceMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
