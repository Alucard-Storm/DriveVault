import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/maintenance_records_table.dart';
import '../tables/service_reminders_table.dart';

part 'maintenance_dao.g.dart';

/// Maintenance records and service reminders are tightly coupled by
/// [MaintenanceRecords.reminderId] and always queried together on the
/// maintenance screen, so one accessor covers both tables.
@DriftAccessor(tables: [MaintenanceRecords, ServiceReminders])
class MaintenanceDao extends DatabaseAccessor<AppDatabase>
    with _$MaintenanceDaoMixin {
  MaintenanceDao(super.db);

  Stream<List<MaintenanceRecord>> watchRecordsForVehicle(String vehicleId) =>
      (select(maintenanceRecords)
            ..where((r) => r.vehicleId.equals(vehicleId))
            ..orderBy([(r) => OrderingTerm.desc(r.performedAt)]))
          .watch();

  Stream<List<ServiceReminder>> watchRemindersForVehicle(String vehicleId) =>
      (select(serviceReminders)..where((r) => r.vehicleId.equals(vehicleId)))
          .watch();

  Future<void> insertRecord(MaintenanceRecordsCompanion record) =>
      into(maintenanceRecords).insert(record);

  Future<void> insertReminder(ServiceRemindersCompanion reminder) =>
      into(serviceReminders).insert(reminder);

  Future<void> deleteReminder(String id) =>
      (delete(serviceReminders)..where((r) => r.id.equals(id))).go();

  Future<List<MaintenanceRecord>> getRecordsForReminder(String reminderId) =>
      (select(maintenanceRecords)
            ..where((r) => r.reminderId.equals(reminderId))
            ..orderBy([(r) => OrderingTerm.desc(r.performedAt)]))
          .get();
}
