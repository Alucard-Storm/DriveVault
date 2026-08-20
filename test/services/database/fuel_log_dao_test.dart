import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FuelLogDao', () {
    late AppDatabase db;

    setUp(() async {
      db = AppDatabase.forTesting();
      await db.into(db.vehicles).insert(VehiclesCompanion.insert(
            id: 'vehicle-1',
            name: 'Test Car',
            make: 'Test',
            model: 'Car',
            year: 2020,
          ));
    });

    tearDown(() => db.close());

    test('getLogsForVehicle returns logs ordered by filledAt ascending',
        () async {
      await db.fuelLogDao.insertLog(FuelLogsCompanion.insert(
        id: 'fuel-b',
        vehicleId: 'vehicle-1',
        filledAt: DateTime(2026, 2, 1),
        volumeL: 30,
        odometerM: 101000,
      ));
      await db.fuelLogDao.insertLog(FuelLogsCompanion.insert(
        id: 'fuel-a',
        vehicleId: 'vehicle-1',
        filledAt: DateTime(2026, 1, 1),
        volumeL: 28,
        odometerM: 100000,
      ));

      final logs = await db.fuelLogDao.getLogsForVehicle('vehicle-1');

      expect(logs.map((l) => l.id), ['fuel-a', 'fuel-b']);
    });

    test('isFullTank defaults to true when not specified', () async {
      await db.fuelLogDao.insertLog(FuelLogsCompanion.insert(
        id: 'fuel-1',
        vehicleId: 'vehicle-1',
        filledAt: DateTime(2026, 1, 1),
        volumeL: 30,
        odometerM: 100000,
      ));

      final logs = await db.fuelLogDao.getLogsForVehicle('vehicle-1');

      expect(logs.single.isFullTank, isTrue);
    });

    test('deleteLog removes exactly the targeted log', () async {
      await db.fuelLogDao.insertLog(FuelLogsCompanion.insert(
        id: 'fuel-1',
        vehicleId: 'vehicle-1',
        filledAt: DateTime(2026, 1, 1),
        volumeL: 30,
        odometerM: 100000,
      ));
      await db.fuelLogDao.insertLog(FuelLogsCompanion.insert(
        id: 'fuel-2',
        vehicleId: 'vehicle-1',
        filledAt: DateTime(2026, 2, 1),
        volumeL: 28,
        odometerM: 101000,
      ));

      await db.fuelLogDao.deleteLog('fuel-1');

      final logs = await db.fuelLogDao.getLogsForVehicle('vehicle-1');
      expect(logs.map((l) => l.id), ['fuel-2']);
    });
  });
}
