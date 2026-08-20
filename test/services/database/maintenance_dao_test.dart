import 'package:drift/drift.dart' show Value;
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MaintenanceDao', () {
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

    test('watchRemindersForVehicle returns inserted reminders', () async {
      await db.maintenanceDao.insertReminder(ServiceRemindersCompanion.insert(
        id: 'reminder-1',
        vehicleId: 'vehicle-1',
        description: 'Oil change',
        intervalKm: const Value(10000),
      ));

      final reminders =
          await db.maintenanceDao.watchRemindersForVehicle('vehicle-1').first;

      expect(reminders, hasLength(1));
      expect(reminders.single.description, 'Oil change');
      expect(reminders.single.intervalKm, 10000);
    });

    test('deleteReminder removes exactly the targeted reminder', () async {
      await db.maintenanceDao.insertReminder(ServiceRemindersCompanion.insert(
        id: 'reminder-1',
        vehicleId: 'vehicle-1',
        description: 'Oil change',
      ));
      await db.maintenanceDao.insertReminder(ServiceRemindersCompanion.insert(
        id: 'reminder-2',
        vehicleId: 'vehicle-1',
        description: 'Tire rotation',
      ));

      await db.maintenanceDao.deleteReminder('reminder-1');

      final reminders =
          await db.maintenanceDao.watchRemindersForVehicle('vehicle-1').first;
      expect(reminders.map((r) => r.id), ['reminder-2']);
    });

    test('getRecordsForReminder returns only records linked to that reminder',
        () async {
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
      await db.maintenanceDao.insertRecord(MaintenanceRecordsCompanion.insert(
        id: 'record-2',
        vehicleId: 'vehicle-1',
        description: 'Unrelated wash',
        performedAt: DateTime(2026, 1, 2),
      ));

      final records =
          await db.maintenanceDao.getRecordsForReminder('reminder-1');

      expect(records.map((r) => r.id), ['record-1']);
    });

    test('watchRecordsForVehicle orders newest first', () async {
      await db.maintenanceDao.insertRecord(MaintenanceRecordsCompanion.insert(
        id: 'record-1',
        vehicleId: 'vehicle-1',
        description: 'Oil change',
        performedAt: DateTime(2026, 1, 1),
      ));
      await db.maintenanceDao.insertRecord(MaintenanceRecordsCompanion.insert(
        id: 'record-2',
        vehicleId: 'vehicle-1',
        description: 'Tire rotation',
        performedAt: DateTime(2026, 2, 1),
      ));

      final records =
          await db.maintenanceDao.watchRecordsForVehicle('vehicle-1').first;

      expect(records.map((r) => r.id), ['record-2', 'record-1']);
    });
  });
}
