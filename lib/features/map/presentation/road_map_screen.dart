import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/map_constants.dart';
import '../../../services/analytics/trip_series.dart';
import '../application/road_map_providers.dart';

/// Roads only, in grey, with the ones already driven lit up.
class RoadMapScreen extends ConsumerWidget {
  const RoadMapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The platform view reads this once, so wait for the answer before
    // building the map. A failed check just means no position dot.
    final location = ref.watch(roadMapLocationProvider);
    final showLocation = location.value ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('My Roads')),
      body: location.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ref
                .watch(drivenLinesProvider)
                .when(
                  data: (lines) => Stack(
                    children: [
                      _RoadMap(lines: lines, showLocation: showLocation),
                      if (lines.isEmpty)
                        const Align(
                          alignment: Alignment.topCenter,
                          child: Card(
                            margin: EdgeInsets.all(16),
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'Record a trip to light up your first road.',
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) =>
                      Center(child: Text('Could not load map: $e')),
                ),
    );
  }
}

class _RoadMap extends StatefulWidget {
  const _RoadMap({required this.lines, required this.showLocation});

  final List<List<LatLng>> lines;
  final bool showLocation;

  @override
  State<_RoadMap> createState() => _RoadMapState();
}

class _RoadMapState extends State<_RoadMap> {
  MapLibreMapController? _controller;

  @override
  Widget build(BuildContext context) {
    // With nothing driven yet, follow the user so there are roads to see.
    final follow = widget.showLocation && widget.lines.isEmpty;
    return MapLibreMap(
      styleString: monochromeRoadStyle,
      initialCameraPosition: CameraPosition(
        target: const LatLng(20, 0),
        zoom: follow ? 15 : 1,
      ),
      myLocationEnabled: widget.showLocation,
      myLocationTrackingMode: follow
          ? MyLocationTrackingMode.tracking
          : MyLocationTrackingMode.none,
      onMapCreated: (controller) => _controller = controller,
      onStyleLoadedCallback: _drawLines,
    );
  }

  Future<void> _drawLines() async {
    final controller = _controller;
    final lines = widget.lines;
    if (controller == null || lines.isEmpty) return;

    await controller.addGeoJsonSource('driven', {
      'type': 'FeatureCollection',
      'features': [
        for (final line in lines)
          {
            'type': 'Feature',
            'properties': <String, dynamic>{},
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                for (final p in line) [p.longitude, p.latitude],
              ],
            },
          },
      ],
    });
    // A soft halo under a thin core. Both are translucent, so roads driven
    // more often build up brighter.
    await controller.addLineLayer(
      'driven',
      'driven-glow',
      const LineLayerProperties(
        lineColor: drivenRoadColor,
        lineWidth: 10,
        lineBlur: 8,
        lineOpacity: 0.25,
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
        lineOpacity: 0.7,
        lineCap: 'round',
        lineJoin: 'round',
      ),
    );
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        boundsFor([for (final line in lines) ...line]),
        left: 32,
        top: 32,
        right: 32,
        bottom: 32,
      ),
    );
  }
}
