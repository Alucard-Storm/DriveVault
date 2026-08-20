import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';
import 'vehicle_providers.dart';

final maintenanceRecordsProvider =
    StreamProvider<List<MaintenanceRecord>>((ref) async* {
  final vehicle = await ref.watch(primaryVehicleProvider.future);
  if (vehicle == null) {
    yield const [];
    return;
  }
  yield* ref.watch(maintenanceDaoProvider).watchRecordsForVehicle(vehicle.id);
});

final serviceRemindersProvider =
    StreamProvider<List<ServiceReminder>>((ref) async* {
  final vehicle = await ref.watch(primaryVehicleProvider.future);
  if (vehicle == null) {
    yield const [];
    return;
  }
  yield* ref.watch(maintenanceDaoProvider).watchRemindersForVehicle(vehicle.id);
});
