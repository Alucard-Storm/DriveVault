import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../services/database/daos/trip_dao.dart';
import '../../../shared/providers/database_provider.dart';

/// The single vehicle profile for Phase 1 — the first (seeded) vehicle.
final primaryVehicleProvider = StreamProvider<Vehicle?>((ref) {
  return ref.watch(vehicleDaoProvider).watchAllVehicles().map((vehicles) {
    if (vehicles.isEmpty) return null;
    final sorted = [...vehicles]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return sorted.first;
  });
});

final vehicleLifetimeSummaryProvider = FutureProvider<TripSummary>((ref) async {
  final vehicle = await ref.watch(primaryVehicleProvider.future);
  if (vehicle == null) return TripSummary.empty;
  return ref.watch(tripDaoProvider).lifetimeSummaryForVehicle(vehicle.id);
});
