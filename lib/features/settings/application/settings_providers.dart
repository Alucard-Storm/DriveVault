import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';

/// The persisted storage mode. Always 'local_only' today (Supabase cloud
/// sync doesn't exist yet — this is Phase 4 work), seeded lazily on first
/// read so the value already exists in the schema Phase 4 will later read
/// and write, rather than inventing persistence for it then.
final storageModeProvider = FutureProvider<String>((ref) async {
  final db = ref.watch(databaseProvider);
  final existing = await (db.select(db.appSettings)
        ..where((s) => s.key.equals('storage_mode')))
      .getSingleOrNull();
  if (existing != null) return existing.value;

  await db.into(db.appSettings).insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: 'storage_mode', value: 'local_only'),
      );
  return 'local_only';
});

const _autoDetectSettingsKey = 'auto_trip_detection_enabled';

/// Whether automatic (background) trip detection is on. Reactive via
/// `watchValue` — not a one-shot `getValue` read — so toggling it in
/// Settings propagates everywhere it's read, matching the pattern
/// `activeVehicleProvider` already established (a one-shot read here
/// wouldn't self-heal when the setting changes). Defaults to false: an
/// unset key reads back as null, and `null == 'true'` is false.
final autoTripDetectionEnabledProvider = StreamProvider<bool>((ref) => ref
    .watch(appSettingsDaoProvider)
    .watchValue(_autoDetectSettingsKey)
    .map((v) => v == 'true'));

final setAutoTripDetectionEnabledProvider =
    Provider<Future<void> Function(bool)>((ref) => (bool enabled) => ref
        .read(appSettingsDaoProvider)
        .setValue(_autoDetectSettingsKey, enabled ? 'true' : 'false'));
