// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'privacy_zone_dao.dart';

// ignore_for_file: type=lint
mixin _$PrivacyZoneDaoMixin on DatabaseAccessor<AppDatabase> {
  $PrivacyZonesTable get privacyZones => attachedDatabase.privacyZones;
  PrivacyZoneDaoManager get managers => PrivacyZoneDaoManager(this);
}

class PrivacyZoneDaoManager {
  final _$PrivacyZoneDaoMixin _db;
  PrivacyZoneDaoManager(this._db);
  $$PrivacyZonesTableTableManager get privacyZones =>
      $$PrivacyZonesTableTableManager(_db.attachedDatabase, _db.privacyZones);
}
