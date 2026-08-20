import 'package:drift/drift.dart';

/// User-defined locations (home, workplace, etc.) whose route start/end
/// segments get hidden before a trip's route is displayed or exported.
/// Deliberately no @TableIndex: a handful of rows needs no index, and this
/// keeps the schemaVersion 1->2 onUpgrade migration identical in shape to
/// onCreate's plain m.createTable() call.
class PrivacyZones extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get radiusM => real().withDefault(const Constant(200))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
