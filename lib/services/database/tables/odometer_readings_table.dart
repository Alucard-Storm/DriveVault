import 'package:drift/drift.dart';

import 'vehicles_table.dart';

/// A manual odometer reading. A vehicle's baseline odometer is just its
/// first reading — no separate column on Vehicles, which would need a
/// riskier addColumn migration instead of a plain createTable.
class OdometerReadings extends Table {
  TextColumn get id => text()();
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  DateTimeColumn get recordedAt => dateTime()();
  RealColumn get odometerM => real()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
