import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/import/google_timeline_importer.dart';
import '../../../services/import/google_timeline_parser.dart';
import '../../../shared/providers/database_provider.dart';
import '../../analytics/application/analytics_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../vehicles/application/odometer_providers.dart';
import '../../vehicles/application/vehicle_providers.dart';

/// Picks a Google Maps Timeline export, confirms, and imports its drives into
/// the active vehicle. Reports progress and the result in snack bars.
Future<void> pickAndImportTimeline(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  // `ref` dies when this screen is left, and the import outlives the screen.
  final container = ProviderScope.containerOf(context);
  void say(String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));

  try {
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
        label: 'JSON',
        extensions: ['json'],
        mimeTypes: ['application/json'],
        uniformTypeIdentifiers: ['public.json'],
      ),
    ]);
    if (file == null) return;

    say('Reading Timeline file…');
    // Not readAsString(): the Android picker decodes that as Latin-1 and
    // turns every degree sign in the file into garbage.
    final content = utf8.decode(await file.readAsBytes(), allowMalformed: true);
    final drives = await parseGoogleTimelineInBackground(content);
    final vehicle = await container.read(activeVehicleProvider.future);
    messenger.hideCurrentSnackBar();
    if (drives.isEmpty || vehicle == null) {
      say('No drives found in that file.');
      return;
    }
    if (!context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Import ${drives.length} drives?'),
        content: Text(
          'They will be added to ${vehicle.name}. Timeline can\'t tell '
          'whether you were driving or a passenger. Drives that overlap '
          'trips already saved are skipped.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final imported = await importTimelineDrives(
      container.read(databaseProvider),
      drives,
      vehicleId: vehicle.id,
    );
    container.invalidate(allTripsProvider);
    container.invalidate(dashboardSummaryProvider);
    container.invalidate(vehicleLifetimeSummaryProvider);
    container.invalidate(currentOdometerProvider);
    say('Imported $imported drives, skipped ${drives.length - imported}.');
  } on FormatException {
    messenger.hideCurrentSnackBar();
    say('That file is not a Google Maps Timeline export.');
  } catch (e) {
    messenger.hideCurrentSnackBar();
    say('Import failed: $e');
  }
}
