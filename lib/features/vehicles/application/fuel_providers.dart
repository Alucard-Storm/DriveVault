import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';
import 'vehicle_providers.dart';

/// Newest first, for display. Economy calculations reverse this to
/// ascending order before calling into fuel_engine.dart.
final fuelLogsProvider = StreamProvider<List<FuelLog>>((ref) async* {
  final vehicle = await ref.watch(primaryVehicleProvider.future);
  if (vehicle == null) {
    yield const [];
    return;
  }
  yield* ref.watch(fuelLogDaoProvider).watchLogsForVehicle(vehicle.id);
});
