import 'package:drift/drift.dart';

import 'vehicles_table.dart';

class Trips extends Table {
  TextColumn get id => text()();
  TextColumn get vehicleId => text().references(Vehicles, #id)();

  DateTimeColumn get startedAt => dateTime()();
  // Null while the trip is in progress; set when the trip is stopped.
  DateTimeColumn get endedAt => dateTime().nullable()();

  RealColumn get distanceM => real().withDefault(const Constant(0))();
  IntColumn get durationS => integer().withDefault(const Constant(0))();
  IntColumn get movingDurationS => integer().withDefault(const Constant(0))();
  IntColumn get stoppedDurationS => integer().withDefault(const Constant(0))();

  RealColumn get averageSpeedMps => real().withDefault(const Constant(0))();
  RealColumn get maximumSpeedMps => real().withDefault(const Constant(0))();

  RealColumn get startLat => real().nullable()();
  RealColumn get startLng => real().nullable()();
  RealColumn get endLat => real().nullable()();
  RealColumn get endLng => real().nullable()();

  // Left null in Phase 1: no offline reverse-geocoding capability yet.
  TextColumn get startCity => text().nullable()();
  TextColumn get endCity => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}
