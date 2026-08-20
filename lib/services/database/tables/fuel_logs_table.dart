import 'package:drift/drift.dart';

import 'vehicles_table.dart';

class FuelLogs extends Table {
  TextColumn get id => text()();
  TextColumn get vehicleId => text().references(Vehicles, #id)();
  DateTimeColumn get filledAt => dateTime()();
  RealColumn get volumeL => real()();
  // What the receipt actually shows; price/L is derived from this at the
  // display layer rather than stored, since the reverse direction
  // accumulates rounding error.
  RealColumn get costTotal => real().nullable()();
  RealColumn get odometerM => real()();
  // Most fill-ups are full-to-full; partial is the exception a user flags.
  BoolColumn get isFullTank => boolean().withDefault(const Constant(true))();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
