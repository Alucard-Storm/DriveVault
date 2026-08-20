import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../services/database/daos/trip_dao.dart';
import '../../../services/vehicle/vehicle_selection_engine.dart';
import '../../../shared/providers/database_provider.dart';

const _activeVehicleSettingsKey = 'active_vehicle_id';

/// All vehicles, reactive to add/switch. Exposed (not private) — the
/// vehicle switcher sheet needs the full list, not just the active one.
final vehicleListProvider = StreamProvider<List<Vehicle>>(
  (ref) => ref.watch(vehicleDaoProvider).watchAllVehicles(),
);

/// The persisted explicit vehicle selection, reactive to writes — a plain
/// one-shot `getValue` read here would mean `setActiveVehicleProvider`
/// writes app_settings but nothing ever re-reads it (the exact
/// FutureProvider-doesn't-self-heal footgun already hit in
/// `SettingsScreen._confirmAndDelete`), so `activeVehicleProvider` below
/// would silently ignore a vehicle switch.
final _activeVehicleIdSettingProvider = StreamProvider<String?>(
  (ref) => ref.watch(appSettingsDaoProvider).watchValue(_activeVehicleSettingsKey),
);

/// The vehicle whose stats/odometer/fuel/maintenance/tracking flows apply
/// by default. Resolved via [resolveActiveVehicle]: an explicit user
/// selection (persisted in app_settings) wins if it still points at a real
/// vehicle, else the most-recently-used vehicle, else the earliest-created
/// one. Both `.future` watches below are read before any other awaits so
/// each is tracked as a dependency and the provider rebuilds whenever
/// either the vehicle list, the explicit selection, or a new trip lands.
final activeVehicleProvider = StreamProvider<Vehicle?>((ref) async* {
  final vehicles = await ref.watch(vehicleListProvider.future);
  if (vehicles.isEmpty) {
    yield null;
    return;
  }
  final explicitId = await ref.watch(_activeVehicleIdSettingProvider.future);
  // Unfiltered by vehicle — MRU resolution needs trips across all
  // vehicles, unlike every other getAllTrips(vehicleId: ...) call site.
  final recentTrips = await ref.watch(tripDaoProvider).getAllTrips();
  yield resolveActiveVehicle(
    vehicles: vehicles,
    recentTrips: recentTrips,
    explicitActiveId: explicitId,
  );
});

/// Explicitly switches the active vehicle (persisted, wins over the
/// most-recently-used/earliest-created fallbacks until changed again).
final setActiveVehicleProvider = Provider<Future<void> Function(String)>(
  (ref) => (String vehicleId) => ref
      .read(appSettingsDaoProvider)
      .setValue(_activeVehicleSettingsKey, vehicleId),
);

final vehicleLifetimeSummaryProvider = FutureProvider<TripSummary>((ref) async {
  final vehicle = await ref.watch(activeVehicleProvider.future);
  if (vehicle == null) return TripSummary.empty;
  return ref.watch(tripDaoProvider).lifetimeSummaryForVehicle(vehicle.id);
});
