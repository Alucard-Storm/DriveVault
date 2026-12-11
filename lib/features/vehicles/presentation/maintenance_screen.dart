import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../services/database/app_database.dart';
import '../../../services/vehicle/service_reminder_engine.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/widgets/section_header.dart';
import '../application/maintenance_providers.dart';
import '../application/odometer_providers.dart';
import '../application/vehicle_providers.dart';

class MaintenanceScreen extends ConsumerWidget {
  const MaintenanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(serviceRemindersProvider);
    final records = ref.watch(maintenanceRecordsProvider);
    final currentOdometer = ref.watch(currentOdometerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Maintenance')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddSheet(context),
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader('Due / Overdue'),
          reminders.when(
            data: (reminderList) {
              if (reminderList.isEmpty) {
                return const Text('No reminders set',
                    style: TextStyle(color: AppColors.onSurfaceMuted));
              }
              return records.when(
                data: (recordList) => currentOdometer.when(
                  data: (odometerM) {
                    if (odometerM == null) {
                      return const Text(
                        'Set your odometer to see due dates',
                        style: TextStyle(color: AppColors.onSurfaceMuted),
                      );
                    }
                    return Column(
                      children: [
                        for (final reminder in reminderList)
                          _ReminderTile(
                            reminder: reminder,
                            status: statusFor(
                              reminder,
                              currentOdometerM: odometerM,
                              now: DateTime.now(),
                              linkedRecords: recordList
                                  .where((r) => r.reminderId == reminder.id)
                                  .toList(),
                            ),
                          ),
                      ],
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('$e'),
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('$e'),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load reminders: $e'),
          ),
          const SizedBox(height: 24),
          const SectionHeader('History'),
          records.when(
            data: (recordList) => recordList.isEmpty
                ? const Text('No maintenance logged yet',
                    style: TextStyle(color: AppColors.onSurfaceMuted))
                : Column(
                    children: [
                      for (final record in recordList)
                        Card(
                          child: ListTile(
                            title: Text(record.description),
                            subtitle: Text(
                                DateFormat.yMMMd().format(record.performedAt)),
                            trailing: record.cost == null
                                ? null
                                : Text('₹${record.cost!.toStringAsFixed(0)}'),
                          ),
                        ),
                    ],
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load history: $e'),
          ),
        ],
      ),
    );
  }

  void _showAddSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => const _AddMaintenanceSheet(),
    );
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.reminder, required this.status});

  final ServiceReminder reminder;
  final ReminderStatus status;

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[];
    if (status.kmRemaining != null) {
      subtitleParts.add(
        status.kmRemaining! >= 0
            ? '${status.kmRemaining!.toStringAsFixed(0)} km remaining'
            : '${(-status.kmRemaining!).toStringAsFixed(0)} km overdue',
      );
    }
    if (status.daysRemaining != null) {
      subtitleParts.add(
        status.daysRemaining! >= 0
            ? '${status.daysRemaining} days remaining'
            : '${-status.daysRemaining!} days overdue',
      );
    }
    if (subtitleParts.isEmpty) subtitleParts.add('No baseline yet');

    return Card(
      child: ListTile(
        leading: Icon(
          status.isOverdue ? Icons.warning_amber : Icons.build_outlined,
          color: status.isOverdue ? AppColors.stop : AppColors.accent,
        ),
        title: Text(reminder.description),
        subtitle: Text(subtitleParts.join(' · ')),
      ),
    );
  }
}

class _AddMaintenanceSheet extends ConsumerStatefulWidget {
  const _AddMaintenanceSheet();

  @override
  ConsumerState<_AddMaintenanceSheet> createState() =>
      _AddMaintenanceSheetState();
}

class _AddMaintenanceSheetState extends ConsumerState<_AddMaintenanceSheet> {
  final _descriptionController = TextEditingController();
  final _costController = TextEditingController();
  final _intervalKmController = TextEditingController();
  final _intervalDaysController = TextEditingController();
  bool _isReminder = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    _costController.dispose();
    _intervalKmController.dispose();
    _intervalDaysController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final description = _descriptionController.text.trim();
    if (description.isEmpty) return;

    final vehicle = await ref.read(activeVehicleProvider.future);
    if (vehicle == null) return;

    if (_isReminder) {
      final intervalKm = double.tryParse(_intervalKmController.text);
      final intervalDays = int.tryParse(_intervalDaysController.text);
      await ref.read(maintenanceDaoProvider).insertReminder(
            ServiceRemindersCompanion.insert(
              id: const Uuid().v4(),
              vehicleId: vehicle.id,
              description: description,
              intervalKm: Value(intervalKm),
              intervalDays: Value(intervalDays),
            ),
          );
    } else {
      final cost = double.tryParse(_costController.text);
      await ref.read(maintenanceDaoProvider).insertRecord(
            MaintenanceRecordsCompanion.insert(
              id: const Uuid().v4(),
              vehicleId: vehicle.id,
              description: description,
              performedAt: DateTime.now(),
              cost: Value(cost),
            ),
          );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Log Maintenance')),
              ButtonSegment(value: true, label: Text('New Reminder')),
            ],
            selected: {_isReminder},
            onSelectionChanged: (s) => setState(() => _isReminder = s.first),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _descriptionController,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: 12),
          if (_isReminder) ...[
            TextField(
              controller: _intervalKmController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'Every N km (optional)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _intervalDaysController,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Every N days (optional)'),
            ),
          ] else
            TextField(
              controller: _costController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Cost (optional)'),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _save,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }
}
