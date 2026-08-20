import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/database/app_database.dart';
import '../../services/database/daos/app_settings_dao.dart';
import '../../services/database/daos/fuel_log_dao.dart';
import '../../services/database/daos/maintenance_dao.dart';
import '../../services/database/daos/odometer_dao.dart';
import '../../services/database/daos/privacy_zone_dao.dart';
import '../../services/database/daos/trip_dao.dart';
import '../../services/database/daos/vehicle_dao.dart';

/// The open [AppDatabase] instance. Overridden with the real, opened
/// database at app startup (see main.dart), and with an in-memory instance
/// in tests via [ProviderContainer] overrides.
final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('databaseProvider must be overridden before use');
});

final vehicleDaoProvider = Provider<VehicleDao>(
  (ref) => ref.watch(databaseProvider).vehicleDao,
);

final tripDaoProvider = Provider<TripDao>(
  (ref) => ref.watch(databaseProvider).tripDao,
);

final privacyZoneDaoProvider = Provider<PrivacyZoneDao>(
  (ref) => ref.watch(databaseProvider).privacyZoneDao,
);

final odometerDaoProvider = Provider<OdometerDao>(
  (ref) => ref.watch(databaseProvider).odometerDao,
);

final fuelLogDaoProvider = Provider<FuelLogDao>(
  (ref) => ref.watch(databaseProvider).fuelLogDao,
);

final maintenanceDaoProvider = Provider<MaintenanceDao>(
  (ref) => ref.watch(databaseProvider).maintenanceDao,
);

final appSettingsDaoProvider = Provider<AppSettingsDao>(
  (ref) => ref.watch(databaseProvider).appSettingsDao,
);
