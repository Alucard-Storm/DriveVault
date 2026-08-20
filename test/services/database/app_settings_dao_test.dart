import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppSettingsDao', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase.forTesting());

    tearDown(() => db.close());

    test('getValue returns null for a key that was never set', () async {
      final value = await db.appSettingsDao.getValue('missing_key');
      expect(value, isNull);
    });

    test('setValue then getValue round-trips the value', () async {
      await db.appSettingsDao.setValue('active_vehicle_id', 'vehicle-1');

      final value = await db.appSettingsDao.getValue('active_vehicle_id');

      expect(value, 'vehicle-1');
    });

    test('setValue on an existing key overwrites rather than duplicating',
        () async {
      await db.appSettingsDao.setValue('active_vehicle_id', 'vehicle-1');
      await db.appSettingsDao.setValue('active_vehicle_id', 'vehicle-2');

      final value = await db.appSettingsDao.getValue('active_vehicle_id');

      expect(value, 'vehicle-2');
    });

    test('deleteValue removes the key', () async {
      await db.appSettingsDao.setValue('active_vehicle_id', 'vehicle-1');
      await db.appSettingsDao.deleteValue('active_vehicle_id');

      final value = await db.appSettingsDao.getValue('active_vehicle_id');

      expect(value, isNull);
    });
  });
}
