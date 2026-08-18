import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/vehicles_table.dart';

part 'vehicle_dao.g.dart';

@DriftAccessor(tables: [Vehicles])
class VehicleDao extends DatabaseAccessor<AppDatabase> with _$VehicleDaoMixin {
  VehicleDao(super.db);

  Future<List<Vehicle>> getAllVehicles() => select(vehicles).get();

  Stream<List<Vehicle>> watchAllVehicles() => select(vehicles).watch();

  Future<Vehicle?> getVehicleById(String id) =>
      (select(vehicles)..where((v) => v.id.equals(id))).getSingleOrNull();

  /// The single vehicle profile for Phase 1 (first row created).
  Future<Vehicle?> getPrimaryVehicle() =>
      (select(vehicles)..orderBy([(v) => OrderingTerm.asc(v.createdAt)]))
          .getSingleOrNull();

  Future<int> insertVehicle(VehiclesCompanion vehicle) =>
      into(vehicles).insert(vehicle);
}
