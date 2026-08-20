import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/vehicle/odometer_engine.dart';
import '../../../shared/providers/database_provider.dart';
import 'vehicle_providers.dart';

/// The vehicle's current odometer (anchor reading + distance driven since),
/// or null if no reading has ever been recorded. Reactive to new readings
/// via the DAO's watch stream, matching the "StreamProvider so writes
/// self-heal" convention established for Phase 5's new providers.
final currentOdometerProvider = StreamProvider<double?>((ref) async* {
  final vehicle = await ref.watch(primaryVehicleProvider.future);
  if (vehicle == null) {
    yield null;
    return;
  }

  await for (final readings
      in ref.watch(odometerDaoProvider).watchReadingsForVehicle(vehicle.id)) {
    if (readings.isEmpty) {
      yield null;
      continue;
    }
    final trips = await ref.watch(tripDaoProvider).getAllTrips(vehicleId: vehicle.id);
    yield currentOdometerM(readings.first, trips);
  }
});
