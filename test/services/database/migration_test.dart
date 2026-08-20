import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

/// Validates the schema migration PATH (existing rows survive, new tables
/// land and are usable) against hand-written copies of the real v1/v2 DDL.
/// This does not prove the hand-written DDL is byte-identical to what drift
/// would generate for those schema versions — that stronger guarantee is
/// what drift_dev's schema/SchemaVerifier tooling is for, which is overkill
/// for this app's small "add a few tables" migrations.
void main() {
  const v1TablesSql = '''
    CREATE TABLE "vehicles" (
      "id" TEXT NOT NULL,
      "name" TEXT NOT NULL,
      "make" TEXT NOT NULL,
      "model" TEXT NOT NULL,
      "year" INTEGER NOT NULL,
      "fuel_type" TEXT NULL,
      "created_at" INTEGER NOT NULL,
      PRIMARY KEY ("id")
    );
  ''';
  const tripsTableSql = '''
    CREATE TABLE "trips" (
      "id" TEXT NOT NULL,
      "vehicle_id" TEXT NOT NULL REFERENCES vehicles (id),
      "started_at" INTEGER NOT NULL,
      "ended_at" INTEGER NULL,
      "distance_m" REAL NOT NULL DEFAULT 0.0,
      "duration_s" INTEGER NOT NULL DEFAULT 0,
      "moving_duration_s" INTEGER NOT NULL DEFAULT 0,
      "stopped_duration_s" INTEGER NOT NULL DEFAULT 0,
      "average_speed_mps" REAL NOT NULL DEFAULT 0.0,
      "maximum_speed_mps" REAL NOT NULL DEFAULT 0.0,
      "start_lat" REAL NULL,
      "start_lng" REAL NULL,
      "end_lat" REAL NULL,
      "end_lng" REAL NULL,
      "start_city" TEXT NULL,
      "end_city" TEXT NULL,
      "created_at" INTEGER NOT NULL,
      PRIMARY KEY ("id")
    );
  ''';
  const tripPointsTableSql = '''
    CREATE TABLE "trip_points" (
      "id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
      "trip_id" TEXT NOT NULL REFERENCES trips (id),
      "timestamp" INTEGER NOT NULL,
      "latitude" REAL NOT NULL,
      "longitude" REAL NOT NULL,
      "speed_mps" REAL NULL,
      "altitude_m" REAL NULL,
      "accuracy_m" REAL NULL
    );
  ''';
  const privacyZonesTableSql = '''
    CREATE TABLE "privacy_zones" (
      "id" TEXT NOT NULL,
      "name" TEXT NOT NULL,
      "latitude" REAL NOT NULL,
      "longitude" REAL NOT NULL,
      "radius_m" REAL NOT NULL DEFAULT 200.0,
      "created_at" INTEGER NOT NULL,
      PRIMARY KEY ("id")
    );
  ''';
  const appSettingsTableSql = '''
    CREATE TABLE "app_settings" (
      "key" TEXT NOT NULL,
      "value" TEXT NOT NULL,
      PRIMARY KEY ("key")
    );
  ''';

  void insertBaselineData(sqlite3.Database raw, int nowS) {
    raw.execute(
      'INSERT INTO vehicles (id, name, make, model, year, created_at) '
      "VALUES ('vehicle-1', 'Skoda Fabia', 'Skoda', 'Fabia', 2009, ?)",
      [nowS],
    );
    raw.execute(
      'INSERT INTO trips (id, vehicle_id, started_at, ended_at, distance_m, '
      'duration_s, created_at) '
      "VALUES ('trip-1', 'vehicle-1', ?, ?, 1234.5, 600, ?)",
      [nowS, nowS + 600, nowS],
    );
  }

  Future<void> assertBaselineDataIntact(AppDatabase db) async {
    final vehicles = await db.vehicleDao.getAllVehicles();
    expect(vehicles, hasLength(1));
    expect(vehicles.single.id, 'vehicle-1');
    expect(vehicles.single.make, 'Skoda');

    final trips = await db.tripDao.getAllTrips();
    expect(trips, hasLength(1));
    expect(trips.single.id, 'trip-1');
    expect(trips.single.distanceM, 1234.5);
  }

  Future<void> assertVehicleFeatureTablesUsable(AppDatabase db) async {
    expect(await db.odometerDao.getLatestReading('vehicle-1'), isNull);
    await db.odometerDao.insertReading(OdometerReadingsCompanion.insert(
      id: 'reading-1',
      vehicleId: 'vehicle-1',
      recordedAt: DateTime(2026, 1, 1),
      odometerM: 100000,
    ));
    expect((await db.odometerDao.getLatestReading('vehicle-1'))?.odometerM,
        100000);

    await db.fuelLogDao.insertLog(FuelLogsCompanion.insert(
      id: 'fuel-1',
      vehicleId: 'vehicle-1',
      filledAt: DateTime(2026, 1, 1),
      volumeL: 30,
      odometerM: 100000,
    ));
    expect(await db.fuelLogDao.getLogsForVehicle('vehicle-1'), hasLength(1));

    await db.maintenanceDao.insertReminder(ServiceRemindersCompanion.insert(
      id: 'reminder-1',
      vehicleId: 'vehicle-1',
      description: 'Oil change',
    ));
    await db.maintenanceDao.insertRecord(MaintenanceRecordsCompanion.insert(
      id: 'record-1',
      vehicleId: 'vehicle-1',
      description: 'Oil change',
      performedAt: DateTime(2026, 1, 1),
      reminderId: const Value('reminder-1'),
    ));
    expect(await db.maintenanceDao.getRecordsForReminder('reminder-1'),
        hasLength(1));
  }

  test('upgrading a real v1 database straight to v3 preserves data and '
      'adds every intermediate table (both onUpgrade branches fire)',
      () async {
    final dir = Directory.systemTemp.createTempSync('drivevault_migration_v1');
    final path = '${dir.path}/v1.sqlite';

    final raw = sqlite3.sqlite3.open(path);
    raw.execute(v1TablesSql);
    raw.execute(tripsTableSql);
    raw.execute(tripPointsTableSql);
    final nowS = DateTime(2026, 1, 1).millisecondsSinceEpoch ~/ 1000;
    insertBaselineData(raw, nowS);
    raw.close();

    // Opening the real AppDatabase (schemaVersion 3) against a v1 file
    // triggers onUpgrade(m, 1, 3) — both the `from < 2` and `from < 3`
    // branches must fire in sequence, covering a user who skipped the
    // Phase 3 release entirely and jumps two schema versions at once.
    final db = AppDatabase(NativeDatabase(File(path)));
    addTearDown(db.close);
    addTearDown(() => dir.deleteSync(recursive: true));

    await assertBaselineDataIntact(db);

    final zonesBefore = await db.privacyZoneDao.getAllZones();
    expect(zonesBefore, isEmpty);
    await db.privacyZoneDao.insertZone(PrivacyZonesCompanion.insert(
      id: 'zone-1',
      name: 'Home',
      latitude: 51.5,
      longitude: -0.1,
    ));
    expect(await db.privacyZoneDao.getAllZones(), hasLength(1));

    await assertVehicleFeatureTablesUsable(db);
  });

  test('upgrading a real v2 database to v3 preserves data and adds the '
      'Phase 5 vehicle-feature tables', () async {
    final dir = Directory.systemTemp.createTempSync('drivevault_migration_v2');
    final path = '${dir.path}/v2.sqlite';

    final raw = sqlite3.sqlite3.open(path);
    raw.execute(v1TablesSql);
    raw.execute(tripsTableSql);
    raw.execute(tripPointsTableSql);
    raw.execute(privacyZonesTableSql);
    raw.execute(appSettingsTableSql);
    final nowS = DateTime(2026, 1, 1).millisecondsSinceEpoch ~/ 1000;
    insertBaselineData(raw, nowS);
    raw.execute(
      "INSERT INTO privacy_zones (id, name, latitude, longitude, radius_m, created_at) "
      "VALUES ('zone-1', 'Home', 51.5, -0.1, 200.0, ?)",
      [nowS],
    );
    raw.close();

    // Opening the real AppDatabase (schemaVersion 3) against a v2 file
    // triggers onUpgrade(m, 2, 3) — only the `from < 3` branch should fire.
    final db = AppDatabase(NativeDatabase(File(path)));
    addTearDown(db.close);
    addTearDown(() => dir.deleteSync(recursive: true));

    await assertBaselineDataIntact(db);

    // Pre-existing v2 data (privacy zone) survived untouched.
    final zones = await db.privacyZoneDao.getAllZones();
    expect(zones, hasLength(1));
    expect(zones.single.name, 'Home');

    await assertVehicleFeatureTablesUsable(db);
  });
}
