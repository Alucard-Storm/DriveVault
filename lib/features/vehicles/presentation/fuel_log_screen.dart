import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/database/app_database.dart';
import '../../../services/vehicle/fuel_engine.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../application/fuel_providers.dart';
import '../application/vehicle_providers.dart';

class FuelLogScreen extends ConsumerWidget {
  const FuelLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(fuelLogsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Fuel Log')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddFuelLogSheet(context, ref),
        child: const Icon(Icons.add),
      ),
      body: logs.when(
        data: (list) {
          if (list.isEmpty) {
            return const Center(
              child: Text('No fuel log entries yet',
                  style: TextStyle(color: AppColors.onSurfaceMuted)),
            );
          }

          // fuel_engine.dart expects ascending order.
          final ascending = list.reversed.toList();
          final avgEconomy = lifetimeAverageKmPerL(ascending);
          final totalCost = totalFuelCost(ascending);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SectionHeader('Summary'),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Average Economy',
                      value: formatFuelEconomyKmPerL(avgEconomy),
                    ),
                  ),
                  Expanded(
                    child: StatTile(
                      label: 'Total Spend',
                      value: '₹${totalCost.toStringAsFixed(0)}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const SectionHeader('Fill-ups'),
              for (final log in list)
                Card(
                  child: ListTile(
                    title: Text(DateFormat.yMMMd().format(log.filledAt)),
                    subtitle: Text(
                      '${log.volumeL.toStringAsFixed(1)} L'
                      '${log.isFullTank ? ' (full tank)' : ' (partial)'}',
                    ),
                    trailing: log.costTotal == null
                        ? null
                        : Text('₹${log.costTotal!.toStringAsFixed(0)}'),
                  ),
                ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load fuel log: $e')),
      ),
    );
  }

  Future<void> _showAddFuelLogSheet(BuildContext context, WidgetRef ref) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => const _AddFuelLogSheet(),
    );
  }
}

class _AddFuelLogSheet extends ConsumerStatefulWidget {
  const _AddFuelLogSheet();

  @override
  ConsumerState<_AddFuelLogSheet> createState() => _AddFuelLogSheetState();
}

class _AddFuelLogSheetState extends ConsumerState<_AddFuelLogSheet> {
  final _volumeController = TextEditingController();
  final _costController = TextEditingController();
  final _odometerController = TextEditingController();
  bool _isFullTank = true;

  @override
  void dispose() {
    _volumeController.dispose();
    _costController.dispose();
    _odometerController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final volumeL = double.tryParse(_volumeController.text);
    final odometerKm = double.tryParse(_odometerController.text);
    if (volumeL == null || odometerKm == null) return;
    final costTotal = double.tryParse(_costController.text);

    final vehicle = await ref.read(activeVehicleProvider.future);
    if (vehicle == null) return;

    await ref.read(fuelLogDaoProvider).insertLog(FuelLogsCompanion.insert(
          id: const Uuid().v4(),
          vehicleId: vehicle.id,
          filledAt: DateTime.now(),
          volumeL: volumeL,
          odometerM: odometerKm * 1000,
          costTotal: Value(costTotal),
          isFullTank: Value(_isFullTank),
        ));

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Add Fill-up',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          TextField(
            controller: _volumeController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Volume (L)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _odometerController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Odometer (km)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _costController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Total cost (optional)'),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Full tank'),
            value: _isFullTank,
            onChanged: (v) => setState(() => _isFullTank = v),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _save,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }
}
