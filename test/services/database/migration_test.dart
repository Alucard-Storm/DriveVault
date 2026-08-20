import 'dart:io';

import 'package:drift/native.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3;

/// Validates the v1 -> v2 migration PATH (existing rows survive, the two
/// new tables land and are usable) against a hand-written copy of the real
/// v1 DDL. This does not prove the hand-written v1 DDL is byte-identical to
/// what drift would generate for schemaVersion 1 — that stronger guarantee
/// is what drift_dev's schema/SchemaVerifier tooling is for, which is
/// overkill for this app's single "add two tables" migration.
void main() {
  test('upgrading a real v1 database to v2 preserves data and adds tables',
      () async {
    final dir = Directory.systemTemp.createTempSync('drivevault_migration');
    final path = '${dir.path}/v1.sqlite';

    // Step 1: create a v1 database using the exact DDL confirmed live
    // against this codebase's schemaVersion 1 (columns are DateTime ->
    // INTEGER unix-epoch seconds, confirmed via sqlite_master.sql).
    final raw = sqlite3.sqlite3.open(path);
    raw.execute('''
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
    ''');
    raw.execute('''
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
    ''');
    raw.execute('''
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
    ''');

    final nowS = DateTime(2026, 1, 1).millisecondsSinceEpoch ~/ 1000;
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
    raw.close();

    // Step 2: open the real AppDatabase (schemaVersion 2) against the same
    // file. This must trigger the real onUpgrade(m, 1, 2) path.
    final db = AppDatabase(NativeDatabase(File(path)));
    addTearDown(db.close);
    addTearDown(() => dir.deleteSync(recursive: true));

    // Pre-existing data survived the upgrade untouched.
    final vehicles = await db.vehicleDao.getAllVehicles();
    expect(vehicles, hasLength(1));
    expect(vehicles.single.id, 'vehicle-1');
    expect(vehicles.single.make, 'Skoda');

    final trips = await db.tripDao.getAllTrips();
    expect(trips, hasLength(1));
    expect(trips.single.id, 'trip-1');
    expect(trips.single.distanceM, 1234.5);

    // New tables exist and are usable.
    final zonesBefore = await db.privacyZoneDao.getAllZones();
    expect(zonesBefore, isEmpty);

    await db.privacyZoneDao.insertZone(PrivacyZonesCompanion.insert(
      id: 'zone-1',
      name: 'Home',
      latitude: 51.5,
      longitude: -0.1,
    ));
    final zonesAfter = await db.privacyZoneDao.getAllZones();
    expect(zonesAfter, hasLength(1));
    expect(zonesAfter.single.name, 'Home');

    await db.into(db.appSettings).insert(
          AppSettingsCompanion.insert(key: 'storage_mode', value: 'local_only'),
        );
    final settingRow = await (db.select(db.appSettings)
          ..where((s) => s.key.equals('storage_mode')))
        .getSingle();
    expect(settingRow.value, 'local_only');
  });
}
