import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OdometerDao', () {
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

    test('getLatestReading returns null when no readings exist', () async {
      expect(await db.odometerDao.getLatestReading('vehicle-1'), isNull);
    });

    test('getLatestReading returns the most recently recorded reading',
        () async {
      await db.odometerDao.insertReading(OdometerReadingsCompanion.insert(
        id: 'reading-1',
        vehicleId: 'vehicle-1',
        recordedAt: DateTime(2026, 1, 1),
        odometerM: 100000,
      ));
      await db.odometerDao.insertReading(OdometerReadingsCompanion.insert(
        id: 'reading-2',
        vehicleId: 'vehicle-1',
        recordedAt: DateTime(2026, 2, 1),
        odometerM: 101500,
      ));

      final latest = await db.odometerDao.getLatestReading('vehicle-1');

      expect(latest?.id, 'reading-2');
      expect(latest?.odometerM, 101500);
    });

    test('watchReadingsForVehicle orders newest first', () async {
      await db.odometerDao.insertReading(OdometerReadingsCompanion.insert(
        id: 'reading-1',
        vehicleId: 'vehicle-1',
        recordedAt: DateTime(2026, 1, 1),
        odometerM: 100000,
      ));
      await db.odometerDao.insertReading(OdometerReadingsCompanion.insert(
        id: 'reading-2',
        vehicleId: 'vehicle-1',
        recordedAt: DateTime(2026, 2, 1),
        odometerM: 101500,
      ));

      final readings =
          await db.odometerDao.watchReadingsForVehicle('vehicle-1').first;

      expect(readings.map((r) => r.id), ['reading-2', 'reading-1']);
    });
  });
}
