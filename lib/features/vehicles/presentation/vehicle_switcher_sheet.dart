import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../application/vehicle_providers.dart';

class VehicleSwitcherSheet extends ConsumerWidget {
  const VehicleSwitcherSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehicleListProvider);
    final activeId = ref.watch(activeVehicleProvider).value?.id;

    return SafeArea(
      child: vehicles.when(
        data: (list) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Switch Vehicle',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            for (final vehicle in list)
              ListTile(
                leading:
                    const Icon(Icons.directions_car, color: AppColors.accent),
                title: Text(vehicle.name),
                subtitle:
                    Text([
                  '${vehicle.make} ${vehicle.model}'.trim(),
                  '${vehicle.year}',
                ].where((p) => p.isNotEmpty).join(' · ')),
                trailing: vehicle.id == activeId
                    ? const Icon(Icons.check, color: AppColors.accent)
                    : null,
                onTap: () async {
                  await ref.read(setActiveVehicleProvider)(vehicle.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
        loading: () => const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Could not load vehicles: $e'),
        ),
      ),
    );
  }
}
