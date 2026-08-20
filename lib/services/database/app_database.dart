import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'daos/app_settings_dao.dart';
import 'daos/fuel_log_dao.dart';
import 'daos/maintenance_dao.dart';
import 'daos/odometer_dao.dart';
import 'daos/privacy_zone_dao.dart';
import 'daos/trip_dao.dart';
import 'daos/vehicle_dao.dart';
import 'encryption/db_passphrase_provider.dart';
import 'seed/seed_data.dart';
import 'tables/app_settings_table.dart';
import 'tables/fuel_logs_table.dart';
import 'tables/maintenance_records_table.dart';
import 'tables/odometer_readings_table.dart';
import 'tables/privacy_zones_table.dart';
import 'tables/service_reminders_table.dart';
import 'tables/trip_points_table.dart';
import 'tables/trips_table.dart';
import 'tables/vehicles_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Vehicles,
    Trips,
    TripPoints,
    PrivacyZones,
    AppSettings,
    OdometerReadings,
    FuelLogs,
    ServiceReminders,
    MaintenanceRecords,
  ],
  daos: [
    VehicleDao,
    TripDao,
    PrivacyZoneDao,
    OdometerDao,
    FuelLogDao,
    MaintenanceDao,
    AppSettingsDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await seedDefaultVehicleIfNeeded(this);
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(privacyZones);
            await m.createTable(appSettings);
          }
          if (from < 3) {
            await m.createTable(odometerReadings);
            await m.createTable(fuelLogs);
            await m.createTable(serviceReminders);
            await m.createTable(maintenanceRecords);
          }
        },
      );

  /// Deletes all user data (rows only — the encrypted file and its
  /// SQLCipher key stay), then re-seeds a default vehicle since
  /// `Trips.vehicleId` is a required FK and nothing else falls back
  /// gracefully to zero vehicles. Child-first delete order even though FK
  /// enforcement isn't currently on — cheap future-proofing.
  ///
  /// Also clears app_settings (e.g. `active_vehicle_id`, `storage_mode`) —
  /// otherwise a stale setting could point at a vehicle/value that no
  /// longer exists post-deletion. `storageModeProvider` re-seeds its key
  /// lazily on next read, so clearing it here is safe.
  Future<void> deleteAllData() {
    return transaction(() async {
      await delete(fuelLogs).go();
      await delete(maintenanceRecords).go();
      await delete(serviceReminders).go();
      await delete(odometerReadings).go();
      await delete(tripPoints).go();
      await delete(trips).go();
      await delete(privacyZones).go();
      await delete(appSettings).go();
      await delete(vehicles).go();
      await seedDefaultVehicleIfNeeded(this);
    });
  }

  /// Opens (or creates) the encrypted on-device database file.
  static Future<AppDatabase> open() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'drivevault.sqlite'));
    final keyLiteral = await DbPassphraseProvider().getOrCreatePassphrase();

    final executor = NativeDatabase.createInBackground(
      file,
      setup: (rawDb) {
        rawDb.execute('PRAGMA key = "$keyLiteral";');
      },
    );
    return AppDatabase(executor);
  }

  /// In-memory, unencrypted database for tests. Encryption is an at-rest
  /// concern orthogonal to query/business logic correctness.
  factory AppDatabase.forTesting() => AppDatabase(NativeDatabase.memory());
}
