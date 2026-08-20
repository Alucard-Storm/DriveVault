import 'package:drivevault/features/vehicles/application/vehicle_providers.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('activeVehicleProvider', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.forTesting();
      container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
      ]);
    });

    tearDown(() {
      container.dispose();
      db.close();
    });

    test('resolves the auto-seeded vehicle with no explicit selection',
        () async {
      // container.read(provider.future) alone never pumps a StreamProvider
      // — nothing subscribes to the underlying stream to fulfill it. A real
      // widget's ref.watch always provides that subscription; a test needs
      // an explicit container.listen to reproduce it.
      final sub = container.listen(activeVehicleProvider, (_, _) {});
      final vehicle = await container.read(activeVehicleProvider.future);
      expect(vehicle, isNotNull);
      sub.close();
    });

    test('switching via setActiveVehicleProvider is picked up without '
        'a new vehicle/trip forcing the change', () async {
      // Establish a subscription so the provider stays alive and rebuilds
      // as its dependencies change, rather than being read fresh each time.
      final sub = container.listen(activeVehicleProvider, (_, _) {});
      await container.read(activeVehicleProvider.future);

      await db.vehicleDao.insertVehicle(VehiclesCompanion.insert(
        id: 'vehicle-2',
        name: 'Civic',
        make: 'Honda',
        model: 'Civic',
        year: 2018,
      ));
      await pumpEventQueue();

      await container.read(setActiveVehicleProvider)('vehicle-2');
      await pumpEventQueue();

      final vehicle = container.read(activeVehicleProvider).value;
      expect(vehicle?.id, 'vehicle-2');
      sub.close();
    });
  });
}
