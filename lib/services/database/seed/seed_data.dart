import 'package:uuid/uuid.dart';

import '../app_database.dart';

/// Seeds a single default vehicle (Skoda Fabia, 2009 — README's running
/// example) if none exists yet. Satisfies the Phase 1 "vehicle profile"
/// roadmap item without requiring a vehicle-creation flow.
Future<void> seedDefaultVehicleIfNeeded(AppDatabase db) async {
  final existing = await db.select(db.vehicles).get();
  if (existing.isNotEmpty) return;

  await db.into(db.vehicles).insert(
        VehiclesCompanion.insert(
          id: const Uuid().v4(),
          name: 'Skoda Fabia',
          make: 'Skoda',
          model: 'Fabia',
          year: 2009,
        ),
      );
}
