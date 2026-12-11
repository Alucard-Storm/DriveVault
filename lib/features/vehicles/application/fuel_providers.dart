import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../services/vehicle/running_cost_engine.dart';
import '../../../shared/providers/database_provider.dart';
import 'maintenance_providers.dart';
import 'vehicle_providers.dart';

/// Newest first, for display. Economy calculations reverse this to
/// ascending order before calling into fuel_engine.dart.
final fuelLogsProvider = StreamProvider<List<FuelLog>>((ref) async* {
  final vehicle = await ref.watch(activeVehicleProvider.future);
  if (vehicle == null) {
    yield const [];
    return;
  }
  yield* ref.watch(fuelLogDaoProvider).watchLogsForVehicle(vehicle.id);
});

/// Running cost per km for the active vehicle, or null until the fuel log
/// covers a stretch of road.
final runningCostProvider = Provider<AsyncValue<RunningCost?>>((ref) {
  final fuel = ref.watch(fuelLogsProvider);
  final records = ref.watch(maintenanceRecordsProvider);
  if (fuel.hasError) return AsyncError(fuel.error!, fuel.stackTrace!);
  if (records.hasError) return AsyncError(records.error!, records.stackTrace!);
  if (!fuel.hasValue || !records.hasValue) return const AsyncLoading();
  return AsyncData(
    runningCost(fuel.requireValue.reversed.toList(), records.requireValue),
  );
});
