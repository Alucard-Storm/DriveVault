// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'fuel_log_dao.dart';

// ignore_for_file: type=lint
mixin _$FuelLogDaoMixin on DatabaseAccessor<AppDatabase> {
  $VehiclesTable get vehicles => attachedDatabase.vehicles;
  $FuelLogsTable get fuelLogs => attachedDatabase.fuelLogs;
  FuelLogDaoManager get managers => FuelLogDaoManager(this);
}

class FuelLogDaoManager {
  final _$FuelLogDaoMixin _db;
  FuelLogDaoManager(this._db);
  $$VehiclesTableTableManager get vehicles =>
      $$VehiclesTableTableManager(_db.attachedDatabase, _db.vehicles);
  $$FuelLogsTableTableManager get fuelLogs =>
      $$FuelLogsTableTableManager(_db.attachedDatabase, _db.fuelLogs);
}
