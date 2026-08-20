import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VehicleDao', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase.forTesting());

    tearDown(() => db.close());

    test('insertVehicle + getAllVehicles supports more than one vehicle',
        () async {
      // forTesting() runs onCreate, which auto-seeds one default vehicle —
      // assert the two inserted ones are present rather than assuming an
      // empty table.
      await db.vehicleDao.insertVehicle(VehiclesCompanion.insert(
        id: 'vehicle-1',
        name: 'Fabia',
        make: 'Skoda',
        model: 'Fabia',
        year: 2009,
      ));
      await db.vehicleDao.insertVehicle(VehiclesCompanion.insert(
        id: 'vehicle-2',
        name: 'Civic',
        make: 'Honda',
        model: 'Civic',
        year: 2018,
      ));

      final all = await db.vehicleDao.getAllVehicles();

      expect(all.map((v) => v.id).toSet(), containsAll(['vehicle-1', 'vehicle-2']));
    });

    test('watchAllVehicles emits an updated list after a new insert',
        () async {
      final stream = db.vehicleDao.watchAllVehicles();
      final emissions = <int>[];
      final sub = stream.listen((vehicles) => emissions.add(vehicles.length));

      await pumpEventQueue();
      final countBeforeInsert = emissions.last;
      await db.vehicleDao.insertVehicle(VehiclesCompanion.insert(
        id: 'vehicle-1',
        name: 'Fabia',
        make: 'Skoda',
        model: 'Fabia',
        year: 2009,
      ));
      await pumpEventQueue();

      expect(emissions.last, countBeforeInsert + 1);
      await sub.cancel();
    });

    test('getVehicleById returns null for an id that does not exist',
        () async {
      final result = await db.vehicleDao.getVehicleById('does-not-exist');
      expect(result, isNull);
    });
  });
}
