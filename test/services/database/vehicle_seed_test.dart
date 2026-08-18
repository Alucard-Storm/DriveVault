import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/database/seed/seed_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('seedDefaultVehicleIfNeeded', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting();
    });

    tearDown(() => db.close());

    test('seeds exactly one Skoda Fabia 2009 when vehicles table is empty',
        () async {
      await seedDefaultVehicleIfNeeded(db);

      final vehicles = await db.vehicleDao.getAllVehicles();
      expect(vehicles, hasLength(1));
      expect(vehicles.single.make, 'Skoda');
      expect(vehicles.single.model, 'Fabia');
      expect(vehicles.single.year, 2009);
    });

    test('does not seed again when a vehicle already exists', () async {
      await seedDefaultVehicleIfNeeded(db);
      await seedDefaultVehicleIfNeeded(db);

      final vehicles = await db.vehicleDao.getAllVehicles();
      expect(vehicles, hasLength(1));
    });
  });
}
