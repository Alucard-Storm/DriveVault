import 'package:drift/drift.dart';

import 'service_reminders_table.dart';
import 'vehicles_table.dart';

class MaintenanceRecords extends Table {
  TextColumn get id => text()();
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  // Free-text rather than a constrained category enum — simplicity for a
  // single-user personal app; reconsiderable if search/filtering by type
  // ever becomes a real need.
  TextColumn get description => text()();
  DateTimeColumn get performedAt => dateTime()();
  RealColumn get odometerM => real().nullable()();
  RealColumn get cost => real().nullable()();
  TextColumn get notes => text().nullable()();
  // Explicit FK over description string-matching, so a reminder's "last
  // performed" can be resolved reliably instead of fragile text matching.
  TextColumn get reminderId =>
      text().nullable().references(ServiceReminders, #id)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
