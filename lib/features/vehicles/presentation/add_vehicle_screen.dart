import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';
import '../application/vehicle_providers.dart';

class AddVehicleScreen extends ConsumerStatefulWidget {
  const AddVehicleScreen({super.key});

  @override
  ConsumerState<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends ConsumerState<AddVehicleScreen> {
  final _nameController = TextEditingController();
  final _makeController = TextEditingController();
  final _modelController = TextEditingController();
  final _yearController = TextEditingController();
  final _fuelTypeController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _makeController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _fuelTypeController.dispose();
    super.dispose();
  }

  bool get _canSave =>
      _nameController.text.trim().isNotEmpty &&
      _makeController.text.trim().isNotEmpty &&
      _modelController.text.trim().isNotEmpty &&
      int.tryParse(_yearController.text.trim()) != null;

  Future<void> _save() async {
    final year = int.tryParse(_yearController.text.trim());
    if (!_canSave || year == null) return;

    final id = const Uuid().v4();
    final fuelType = _fuelTypeController.text.trim();

    await ref.read(vehicleDaoProvider).insertVehicle(VehiclesCompanion.insert(
          id: id,
          name: _nameController.text.trim(),
          make: _makeController.text.trim(),
          model: _modelController.text.trim(),
          year: year,
          fuelType: fuelType.isEmpty ? const Value.absent() : Value(fuelType),
        ));

    // The new vehicle becomes active immediately — otherwise it's the
    // earliest-created vehicle that stays active until manually switched,
    // which would silently ignore the vehicle someone just added.
    await ref.read(setActiveVehicleProvider)(id);

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Vehicle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Name (e.g. My Fabia)',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _makeController,
            decoration: const InputDecoration(labelText: 'Make'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _modelController,
            decoration: const InputDecoration(labelText: 'Model'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _yearController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Year'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _fuelTypeController,
            decoration: const InputDecoration(
              labelText: 'Fuel type (optional)',
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _canSave ? _save : null,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
    );
  }
}
