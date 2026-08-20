import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/widgets/app_shell.dart';
import '../../vehicles/application/vehicle_providers.dart';
import '../application/settings_providers.dart';
import 'privacy_zone_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storageMode = ref.watch(storageModeProvider);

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
    ref.invalidate(primaryVehicleProvider);

    if (!context.mounted) return;
    ref.read(selectedTabIndexProvider.notifier).state = 0;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
