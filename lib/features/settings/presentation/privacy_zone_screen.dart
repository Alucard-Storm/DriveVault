import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/map_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';
import '../../trips/application/trip_history_providers.dart';

class PrivacyZoneScreen extends ConsumerWidget {
  const PrivacyZoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final zones = ref.watch(privacyZonesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Zones')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'DriveVault hides the beginning and end of a route near any '
              'zone you add here — home, workplace, or anywhere else you '
              'don\'t want to reveal. Tap the map to place a zone.',
              style: TextStyle(color: AppColors.onSurfaceMuted),
            ),
          ),
          const Expanded(child: _ZonePicker()),
          const Divider(height: 1),
          Expanded(
            child: zones.when(
              data: (list) => list.isEmpty
                  ? const Center(
                      child: Text('No privacy zones yet',
                          style: TextStyle(color: AppColors.onSurfaceMuted)),
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final zone = list[index];
                        return ListTile(
                          leading: const Icon(Icons.shield_outlined,
                              color: AppColors.accent),
                          title: Text(zone.name),
                          subtitle: Text('${zone.radiusM.round()} m radius'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: AppColors.stop),
                            onPressed: () => ref
                                .read(privacyZoneDaoProvider)
                                .deleteZone(zone.id),
                          ),
                        );
                      },
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Could not load zones: $e')),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZonePicker extends ConsumerStatefulWidget {
  const _ZonePicker();

  @override
  ConsumerState<_ZonePicker> createState() => _ZonePickerState();
}

class _ZonePickerState extends ConsumerState<_ZonePicker> {
  MapLibreMapController? _controller;
  Circle? _marker;
  LatLng? _picked;
  double _radiusM = 200;
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _onMapTapped(LatLng coordinates) async {
    final controller = _controller;
    if (controller == null) return;

    final previous = _marker;
    if (previous != null) {
      await controller.removeCircle(previous);
    }
    final circle = await controller.addCircle(CircleOptions(
      geometry: coordinates,
      circleColor: '#3DD9C7', // AppColors.accent
      circleRadius: 8,
      circleOpacity: 0.8,
    ));

    setState(() {
      _picked = coordinates;
      _marker = circle;
    });
  }

  Future<void> _saveZone() async {
    final picked = _picked;
    final name = _nameController.text.trim();
    if (picked == null || name.isEmpty) return;

    await ref.read(privacyZoneDaoProvider).insertZone(
          PrivacyZonesCompanion.insert(
            id: const Uuid().v4(),
            name: name,
            latitude: picked.latitude,
            longitude: picked.longitude,
            radiusM: Value(_radiusM),
          ),
        );

    final controller = _controller;
    final marker = _marker;
    if (controller != null && marker != null) {
      await controller.removeCircle(marker);
    }
    setState(() {
      _picked = null;
      _marker = null;
      _nameController.clear();
      _radiusM = 200;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: MapLibreMap(
            styleString: openFreeMapLibertyStyle,
            initialCameraPosition:
                const CameraPosition(target: LatLng(0, 0), zoom: 1),
            onMapCreated: (controller) => _controller = controller,
            onMapClick: (point, coordinates) => _onMapTapped(coordinates),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Zone name (e.g. Home, Workplace)',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Radius', style: TextStyle(color: AppColors.onSurfaceMuted)),
                  Expanded(
                    child: Slider(
                      min: 100,
                      max: 2000,
                      divisions: 19,
                      value: _radiusM,
                      label: '${_radiusM.round()} m',
                      onChanged: (v) => setState(() => _radiusM = v),
                    ),
                  ),
                  SizedBox(
                    width: 56,
                    child: Text('${_radiusM.round()} m',
                        textAlign: TextAlign.end),
                  ),
                ],
              ),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _picked == null ||
                          _nameController.text.trim().isEmpty
                      ? null
                      : _saveZone,
                  child: const Text('Save Zone'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
