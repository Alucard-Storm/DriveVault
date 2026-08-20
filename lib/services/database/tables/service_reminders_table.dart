import 'package:drift/drift.dart';

import 'vehicles_table.dart';

/// A recurring maintenance rule (e.g. "oil change every 10,000 km or 6
/// months"), distinct from MaintenanceRecords which logs what was actually
/// done. Created before MaintenanceRecords so that table's reminderId FK
/// can reference it.
class ServiceReminders extends Table {
  TextColumn get id => text()();
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  TextColumn get description => text()();
  RealColumn get intervalKm => real().nullable()();
  IntColumn get intervalDays => integer().nullable()();
  // Seed values for a reminder created for maintenance done before the app
  // existed; superseded once a MaintenanceRecords row links to this reminder.
  DateTimeColumn get lastPerformedAt => dateTime().nullable()();
  RealColumn get lastPerformedOdometerM => real().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
