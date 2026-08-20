import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'daos/privacy_zone_dao.dart';
import 'daos/trip_dao.dart';
import 'daos/vehicle_dao.dart';
import 'encryption/db_passphrase_provider.dart';
import 'seed/seed_data.dart';
import 'tables/app_settings_table.dart';
import 'tables/privacy_zones_table.dart';
import 'tables/trip_points_table.dart';
import 'tables/trips_table.dart';
import 'tables/vehicles_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Vehicles, Trips, TripPoints, PrivacyZones, AppSettings],
  daos: [VehicleDao, TripDao, PrivacyZoneDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 2;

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
        },
      );

  /// Deletes all user data (rows only — the encrypted file and its
  /// SQLCipher key stay), then re-seeds a default vehicle since
  /// `Trips.vehicleId` is a required FK and nothing else falls back
  /// gracefully to zero vehicles. Child-first delete order even though FK
  /// enforcement isn't currently on — cheap future-proofing.
  Future<void> deleteAllData() {
    return transaction(() async {
      await delete(tripPoints).go();
      await delete(trips).go();
      await delete(privacyZones).go();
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
