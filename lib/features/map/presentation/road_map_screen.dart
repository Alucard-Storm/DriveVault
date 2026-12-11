import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/map_constants.dart';
import '../../../services/analytics/trip_series.dart';
import '../../../services/maps/driven_lines.dart';
import '../application/road_map_providers.dart';

enum RoadFilter {
  all('Show all'),
  recorded('Recorded only'),
  imported('Imported only');

  const RoadFilter(this.label);

  final String label;

  bool includes(DrivenLine line) => switch (this) {
        RoadFilter.all => true,
        RoadFilter.recorded => !line.imported,
        RoadFilter.imported => line.imported,
      };
}

/// Roads only, in grey, with the ones already driven lit up.
class RoadMapScreen extends ConsumerStatefulWidget {
  const RoadMapScreen({super.key});

  @override
  ConsumerState<RoadMapScreen> createState() => _RoadMapScreenState();
}

class _RoadMapScreenState extends ConsumerState<RoadMapScreen> {
  var _filter = RoadFilter.all;

  @override
  Widget build(BuildContext context) {
    // The platform view reads this once, so wait for the answer before
    // building the map. A failed check just means no position dot.
    final location = ref.watch(roadMapLocationProvider);
    final showLocation = location.value ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('My Roads')),
      body: location.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ref.watch(drivenLinesProvider).when(
                data: (lines) => Stack(
                  children: [
                    _RoadMap(
                      lines: lines,
                      filter: _filter,
                      showLocation: showLocation,
                    ),
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SegmentedButton<RoadFilter>(
                              showSelectedIcon: false,
                              segments: [
                                for (final f in RoadFilter.values)
                                  ButtonSegment(value: f, label: Text(f.label)),
                              ],
                              selected: {_filter},
                              onSelectionChanged: (s) =>
                                  setState(() => _filter = s.first),
                            ),
                            if (!lines.any(_filter.includes))
                              Card(
                                margin: const EdgeInsets.only(top: 12),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(lines.isEmpty
                                      ? 'Record a trip to light up your first road.'
                                      : 'Nothing to show for this filter.'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Could not load map: $e')),
              ),
    );
  }
}

class _RoadMap extends StatefulWidget {
  const _RoadMap({
    required this.lines,
    required this.filter,
    required this.showLocation,
  });

  final List<DrivenLine> lines;
  final RoadFilter filter;
  final bool showLocation;

  @override
  State<_RoadMap> createState() => _RoadMapState();
}

class _RoadMapState extends State<_RoadMap> {
  MapLibreMapController? _controller;
  var _styleLoaded = false;

  List<DrivenLine> get _visible => widget.lines.where(widget.filter.includes).toList();

  @override
  void didUpdateWidget(_RoadMap old) {
    super.didUpdateWidget(old);
    if (_styleLoaded &&
        (old.filter != widget.filter || !identical(old.lines, widget.lines))) {
      _showLines();
    }
  }

  @override
  Widget build(BuildContext context) {
    // With nothing driven yet, follow the user so there are roads to see.
    final follow = widget.showLocation && widget.lines.isEmpty;
    return MapLibreMap(
      styleString: monochromeRoadStyle,
      initialCameraPosition:
          CameraPosition(target: const LatLng(20, 0), zoom: follow ? 15 : 1),
      myLocationEnabled: widget.showLocation,
      myLocationTrackingMode: follow
          ? MyLocationTrackingMode.tracking
          : MyLocationTrackingMode.none,
      onMapCreated: (controller) => _controller = controller,
      onStyleLoadedCallback: _addLayers,
    );
  }

  Map<String, dynamic> _geoJson(List<DrivenLine> lines) => {
        'type': 'FeatureCollection',
        'features': [
          for (final line in lines)
            {
              'type': 'Feature',
              'properties': {'imported': line.imported},
              'geometry': {
                'type': 'LineString',
                'coordinates': [
                  for (final p in line.points) [p.longitude, p.latitude],
                ],
              },
            },
        ],
      };

  /// Added even when empty, so a later filter change only swaps the data.
  Future<void> _addLayers() async {
    final controller = _controller;
    if (controller == null) return;

    await controller.addGeoJsonSource('driven', _geoJson(_visible));
    // A soft halo under a thin core. Both are translucent, so roads driven
    // more often build up brighter; imported lines are fainter.
    await controller.addLineLayer(
      'driven',
      'driven-glow',
      const LineLayerProperties(
        lineColor: drivenRoadColor,
        lineWidth: 10,
        lineBlur: 8,
        lineOpacity: ['case', ['get', 'imported'], 0.1, 0.25],
        lineCap: 'round',
        lineJoin: 'round',
      ),
    );
    await controller.addLineLayer(
      'driven',
      'driven-core',
      const LineLayerProperties(
        lineColor: drivenRoadColor,
        lineWidth: 2.5,
        lineOpacity: ['case', ['get', 'imported'], 0.35, 0.7],
        lineCap: 'round',
        lineJoin: 'round',
      ),
    );
    _styleLoaded = true;
    await _frame(_visible);
  }

  Future<void> _showLines() async {
    final lines = _visible;
    await _controller?.setGeoJsonSource('driven', _geoJson(lines));
    await _frame(lines);
  }

  Future<void> _frame(List<DrivenLine> lines) async {
    if (lines.isEmpty) return;
    await _controller?.animateCamera(CameraUpdate.newLatLngBounds(
      boundsFor([for (final line in lines) ...line.points]),
      left: 32,
      top: 32,
      right: 32,
      bottom: 32,
    ));
  }
}
