import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/fuel_logs_table.dart';

part 'fuel_log_dao.g.dart';

@DriftAccessor(tables: [FuelLogs])
class FuelLogDao extends DatabaseAccessor<AppDatabase> with _$FuelLogDaoMixin {
  FuelLogDao(super.db);

  Stream<List<FuelLog>> watchLogsForVehicle(String vehicleId) =>
      (select(fuelLogs)
            ..where((f) => f.vehicleId.equals(vehicleId))
            ..orderBy([(f) => OrderingTerm.desc(f.filledAt)]))
          .watch();

  /// Ascending by filledAt, for the fuel-economy engine.
  Future<List<FuelLog>> getLogsForVehicle(String vehicleId) =>
      (select(fuelLogs)
            ..where((f) => f.vehicleId.equals(vehicleId))
            ..orderBy([(f) => OrderingTerm.asc(f.filledAt)]))
          .get();

  Future<void> insertLog(FuelLogsCompanion log) => into(fuelLogs).insert(log);

  Future<void> deleteLog(String id) =>
      (delete(fuelLogs)..where((f) => f.id.equals(id))).go();
}
