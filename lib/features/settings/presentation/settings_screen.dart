import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../services/gps/models/location_permission_result.dart';
import '../../../services/import/google_timeline_importer.dart';
import '../../../services/import/google_timeline_parser.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/providers/gps_provider.dart';
import '../../../shared/widgets/app_shell.dart';
import '../../analytics/application/analytics_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../tracking/application/auto_trip_detection_controller.dart';
import '../../tracking/application/auto_trip_detection_state.dart';
import '../../vehicles/application/odometer_providers.dart';
import '../../vehicles/application/vehicle_providers.dart';
import '../application/settings_providers.dart';
import 'privacy_zone_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storageMode = ref.watch(storageModeProvider);
    final autoDetectEnabled = ref.watch(autoTripDetectionEnabledProvider);
    final detection = ref.watch(autoTripDetectionControllerProvider);
    // Kept alive so the Timeline import can read it without waiting.
    ref.watch(activeVehicleProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, color: AppColors.accent),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          storageMode.when(
                            data: (mode) =>
                                mode == 'local_only' ? 'Local Only' : mode,
                            loading: () => 'Local Only',
                            error: (e, _) => 'Local Only',
                          ),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'No account, all data stays on this device.',
                          style: TextStyle(color: AppColors.onSurfaceMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.shield_outlined,
                  color: AppColors.accent),
              title: const Text('Privacy Zones'),
              subtitle: const Text('Hide routes near home, work, or anywhere else'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrivacyZoneScreen()),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.radar_outlined, color: AppColors.accent),
              title: const Text('Auto-Detect Trips'),
              subtitle: Text(
                detection.status == AutoTripDetectionStatus.error
                    ? (detection.errorMessage ??
                        'Background detection needs "Always" location access')
                    : 'Automatically start and stop recording — runs even '
                        'when the app is closed. Uses more battery.',
              ),
              value: autoDetectEnabled.value ?? false,
              onChanged: (value) => _onToggleAutoDetect(context, ref, value),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.file_download_outlined,
                  color: AppColors.accent),
              title: const Text('Import Google Timeline'),
              subtitle: const Text('Add past drives from an exported JSON file'),
              onTap: () => _importTimeline(context, ref),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.delete_forever_outlined,
                  color: AppColors.stop),
              title: const Text('Delete All Data',
                  style: TextStyle(color: AppColors.stop)),
              subtitle: const Text('Permanently erase every trip, vehicle, and zone'),
              onTap: () => _confirmAndDelete(context, ref),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onToggleAutoDetect(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    if (!enabled) {
      await ref.read(setAutoTripDetectionEnabledProvider)(false);
      return;
    }

    final result = await ref.read(gpsServiceProvider).ensurePermission();
    if (result != LocationPermissionResult.always) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Background location needed'),
          content: const Text(
            'DriveVault needs "Allow all the time" location access to '
            'detect trips automatically. Grant it in system Settings, or '
            'leave this off and start/stop trips manually.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    await ref.read(setAutoTripDetectionEnabledProvider)(true);
  }

  Future<void> _importTimeline(BuildContext context, WidgetRef ref) async {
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
      final vehicle = container.read(activeVehicleProvider).value;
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

  Future<void> _confirmAndDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete all data?'),
        content: const Text(
          'This permanently deletes all trips, vehicles, and privacy zones. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete', style: TextStyle(color: AppColors.stop)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(databaseProvider).deleteAllData();

    // FutureProviders don't self-heal like StreamProviders do — invalidate
    // the ones that would otherwise show stale cached data post-deletion.
    ref.invalidate(vehicleLifetimeSummaryProvider);
    ref.invalidate(activeVehicleProvider);

    if (!context.mounted) return;
    ref.read(selectedTabIndexProvider.notifier).state = 0;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
