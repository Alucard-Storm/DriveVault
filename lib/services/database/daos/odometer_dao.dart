import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/odometer_readings_table.dart';

part 'odometer_dao.g.dart';

@DriftAccessor(tables: [OdometerReadings])
class OdometerDao extends DatabaseAccessor<AppDatabase>
    with _$OdometerDaoMixin {
  OdometerDao(super.db);

  Stream<List<OdometerReading>> watchReadingsForVehicle(String vehicleId) =>
      (select(odometerReadings)
            ..where((r) => r.vehicleId.equals(vehicleId))
            ..orderBy([(r) => OrderingTerm.desc(r.recordedAt)]))
          .watch();

  Future<OdometerReading?> getLatestReading(String vehicleId) =>
      (select(odometerReadings)
            ..where((r) => r.vehicleId.equals(vehicleId))
            ..orderBy([(r) => OrderingTerm.desc(r.recordedAt)])
            ..limit(1))
          .getSingleOrNull();

  Future<void> insertReading(OdometerReadingsCompanion reading) =>
      into(odometerReadings).insert(reading);
}
