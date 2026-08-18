import 'package:drift/drift.dart';

import 'trips_table.dart';

@TableIndex(name: 'idx_trip_points_trip_id', columns: {#tripId})
class TripPoints extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get tripId => text().references(Trips, #id)();

  DateTimeColumn get timestamp => dateTime()();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get speedMps => real().nullable()();
  RealColumn get altitudeM => real().nullable()();
  RealColumn get accuracyM => real().nullable()();
}
