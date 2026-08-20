import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDatabase.deleteAllData', () {
    late AppDatabase db;

    setUp(() async {
      // forTesting() runs onCreate, which already auto-seeds one default
      // vehicle; insert a second, known-id vehicle so tests can assert
      // specifically that *it* doesn't survive deletion.
      db = AppDatabase.forTesting();
      await db.vehicleDao.insertVehicle(VehiclesCompanion.insert(
        id: 'vehicle-1',
        name: 'Fabia',
        make: 'Skoda',
        model: 'Fabia',
        year: 2009,
      ));
    });

    tearDown(() => db.close());

    test('clears app_settings so a stale key cannot outlive its vehicle',
        () async {
      await db.appSettingsDao.setValue('active_vehicle_id', 'vehicle-1');

      await db.deleteAllData();

      final value = await db.appSettingsDao.getValue('active_vehicle_id');
      expect(value, isNull);
    });

    test('re-seeds exactly one vehicle so the app never has zero vehicles',
        () async {
      await db.deleteAllData();

      final vehicles = await db.vehicleDao.getAllVehicles();
      expect(vehicles, hasLength(1));
      expect(vehicles.single.id, isNot('vehicle-1'));
    });

    test('a stale active_vehicle_id from before deletion does not resolve '
        'to a vehicle that no longer exists', () async {
      await db.appSettingsDao.setValue('active_vehicle_id', 'vehicle-1');

      await db.deleteAllData();

      final storedId = await db.appSettingsDao.getValue('active_vehicle_id');
      final vehicles = await db.vehicleDao.getAllVehicles();

      expect(storedId, isNull);
      expect(vehicles.map((v) => v.id), isNot(contains('vehicle-1')));
    });
  });
}
