import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/privacy_zones_table.dart';

part 'privacy_zone_dao.g.dart';

@DriftAccessor(tables: [PrivacyZones])
class PrivacyZoneDao extends DatabaseAccessor<AppDatabase>
    with _$PrivacyZoneDaoMixin {
  PrivacyZoneDao(super.db);

  Stream<List<PrivacyZone>> watchAllZones() => select(privacyZones).watch();

  Future<List<PrivacyZone>> getAllZones() => select(privacyZones).get();

  Future<void> insertZone(PrivacyZonesCompanion zone) =>
      into(privacyZones).insert(zone);

  Future<void> deleteZone(String id) =>
      (delete(privacyZones)..where((z) => z.id.equals(id))).go();
}
