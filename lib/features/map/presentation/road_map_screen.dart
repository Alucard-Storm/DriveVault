import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/map_constants.dart';
import '../../../services/maps/driven_lines.dart';
import '../../../services/maps/road_snapper.dart';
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

/// Below this zoom a screen covers too much to load every road in it.
const _minLoadZoom = 9.0;

/// Roads are only detailed enough to snap to from about this zoom.
const _minSnapZoom = 13.0;

/// Tracks matched per pass.
const _batch = 300;

/// Roads only, in grey, with the ones already driven lit up. Only the roads in
/// view are loaded, and more load as the map is panned or zoomed.
class RoadMapScreen extends ConsumerStatefulWidget {
  const RoadMapScreen({super.key});

  @override
  ConsumerState<RoadMapScreen> createState() => _RoadMapScreenState();
}

class _RoadMapScreenState extends ConsumerState<RoadMapScreen> {
  var _filter = RoadFilter.all;
  var _zoom = _minSnapZoom;

  static int _band(double z) => z < _minLoadZoom ? 0 : (z < _minSnapZoom ? 1 : 2);

  @override
  Widget build(BuildContext context) {
    // The platform view reads these once, so wait for them before building the
    // map. A failed location check just means no position dot.
    final location = ref.watch(roadMapLocationProvider);
    final start = ref.watch(roadMapStartProvider);
    final area = ref.watch(roadMapLoadedAreaProvider);
    final lines = ref.watch(drivenLinesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Roads')),
      body: location.isLoading || start.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                _RoadMap(
                  // Kept across reloads, so panning never blanks the map.
                  lines: lines.value ?? const [],
                  filter: _filter,
                  period: ref.watch(roadMapPeriodProvider),
                  showLocation: location.value ?? false,
                  start: start.value,
                  loadedArea: area,
                  onNeedArea: (a) =>
                      ref.read(roadMapLoadedAreaProvider.notifier).state = a,
                  onZoom: (z) {
                    // Only the band matters (for hints), so zooming doesn't
                    // rebuild the screen on every change.
                    if (_band(z) != _band(_zoom)) setState(() => _zoom = z);
                  },
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SegmentedButton<RoadPeriod>(
                          showSelectedIcon: false,
                          segments: [
                            for (final p in RoadPeriod.values)
                              ButtonSegment(value: p, label: Text(p.label)),
                          ],
                          selected: {ref.watch(roadMapPeriodProvider)},
                          onSelectionChanged: (s) => ref
                              .read(roadMapPeriodProvider.notifier)
                              .state = s.first,
                        ),
                        const SizedBox(height: 8),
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
                        if (lines.hasError)
                          _hint('Could not load roads: ${lines.error}')
                        else if (_zoom < _minLoadZoom)
                          _hint('Zoom in to load your roads.')
                        else if (_zoom < _minSnapZoom &&
                            _filter != RoadFilter.recorded &&
                            lines.value?.any((l) => l.imported) == true)
                          _hint('Zoom in further to see imported drives on the roads.')
                        else if (lines.hasValue &&
                            !lines.requireValue.any(_filter.includes))
                          _hint('No driven roads here for this filter.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _hint(String text) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: Padding(padding: const EdgeInsets.all(16), child: Text(text)),
      );
}

class _RoadMap extends StatefulWidget {
  const _RoadMap({
    required this.lines,
    required this.filter,
    required this.period,
    required this.showLocation,
    required this.start,
    required this.loadedArea,
    required this.onNeedArea,
    required this.onZoom,
  });

  final List<DrivenLine> lines;
  final RoadFilter filter;
  final RoadPeriod period;
  final bool showLocation;
  final LatLng? start;
  final LatLngBounds? loadedArea;
  final ValueChanged<LatLngBounds> onNeedArea;
  final ValueChanged<double> onZoom;

  @override
  State<_RoadMap> createState() => _RoadMapState();
}

class _RoadMapState extends State<_RoadMap> {
  MapLibreMapController? _controller;
  var _styleLoaded = false;
  var _generation = 0; // drops the result of a snap that a newer one replaced

  List<DrivenLine> get _visible =>
      widget.lines.where(widget.filter.includes).toList();

  /// How much of the roads on screen the matched tracks cover, as of the last
  /// matching pass (panning to ground that is already matched leaves it stale).
  final _coverage = ValueNotifier<({double roadM, double drivenM})?>(null);

  @override
  void dispose() {
    _coverage.dispose();
    super.dispose();
  }

  /// Each track already laid onto the roads, by identity. A track is matched
  /// once and kept, so panning and zooming never redraw what is on screen.
  final _matched = <DrivenLine, List<DrivenLine>>{};

  @override
  void didUpdateWidget(_RoadMap old) {
    super.didUpdateWidget(old);
    if (_styleLoaded &&
        (old.filter != widget.filter || !identical(old.lines, widget.lines))) {
      _onDataChanged();
    }
  }

  /// What to draw: matched tracks as matched, recorded ones not matched yet as
  /// recorded. Imported points are minutes apart, so unmatched they are
  /// straight lines criss-crossing the city; they are only drawn once matched.
  List<DrivenLine> _composed() => [
        for (final line in _visible)
          ...(_matched[line] ?? (line.imported ? const <DrivenLine>[] : [line])),
      ];

  Future<void> _draw() =>
      _controller?.setGeoJsonSource('driven', _geoJson(_composed())) ??
      Future.value();

  /// New data (another area, filter or period): start over, then match what is
  /// on screen.
  Future<void> _onDataChanged() async {
    _matched.clear();
    _coverage.value = null;
    final generation = ++_generation;
    await _draw();
    if (generation == _generation) await _matchNew();
  }

  /// Matches the tracks in view that haven't been, and redraws only if there
  /// were any.
  Future<void> _matchNew() async {
    final controller = _controller;
    if (controller == null || (controller.cameraPosition?.zoom ?? 0) < _minSnapZoom) {
      return;
    }
    final generation = _generation;
    // Read before the async gaps below. Physical pixels are at least the screen
    // whichever unit the platform expects.
    final size = MediaQuery.sizeOf(context) * MediaQuery.devicePixelRatioOf(context);

    try {
      final view = await controller.getVisibleRegion();
      bool inView(LatLng p) =>
          p.latitude >= view.southwest.latitude &&
          p.latitude <= view.northeast.latitude &&
          p.longitude >= view.southwest.longitude &&
          p.longitude <= view.northeast.longitude;
      final waiting = [
        for (final line in _visible)
          if (!_matched.containsKey(line) && line.points.any(inView)) line,
      ];
      if (waiting.isEmpty) return;
      // A bounded batch per pass keeps each step short; the rest follow.
      final todo = waiting.take(_batch).toList();
      final clock = Stopwatch()..start();

      // Only the roads on screen, not every road in every loaded tile.
      final features = await controller.queryRenderedFeaturesInRect(
        Offset.zero & size,
        ['roads'],
        null,
      );
      final tQuery = clock.elapsedMilliseconds;
      if (features.isEmpty) return; // tiles not ready; try again next time

      final result = await snapFeaturesInBackground(
        features,
        [
          for (final line in todo)
            [for (final p in line.points) (p.latitude, p.longitude)],
        ],
        alreadyDriven: [
          for (final lines in _matched.values)
            for (final l in lines)
              [for (final p in l.points) (p.latitude, p.longitude)],
        ],
        view: (
          view.southwest.latitude,
          view.southwest.longitude,
          view.northeast.latitude,
          view.northeast.longitude,
        ),
      );
      if (generation != _generation) return; // the data changed meanwhile

      for (var i = 0; i < todo.length; i++) {
        _matched[todo[i]] = _snappedOrRaw(todo[i], result.lines[i]).toList();
      }
      _coverage.value = result.coverage;
      final tSnap = clock.elapsedMilliseconds;
      await _draw();
      // TEMPORARY timing
      debugPrint('PERF match tracks=${todo.length}/${waiting.length} '
          'features=${features.length} query=${tQuery}ms '
          'snap=${tSnap - tQuery}ms draw=${clock.elapsedMilliseconds - tSnap}ms');
      if (waiting.length > todo.length && generation == _generation) {
        _matchNew();
      }
    } catch (e) {
      // Matching is an enhancement; the plain tracks stay on screen.
      debugPrint('Road matching failed: $e');
    }
  }

  Iterable<DrivenLine> _snappedOrRaw(DrivenLine line, List<List<Pt>> snapped) =>
      snapped.isEmpty
          ? (line.imported ? const <DrivenLine>[] : [line])
          : [
              for (final s in snapped)
                DrivenLine(
                  [for (final p in s) LatLng(p.$1, p.$2)],
                  imported: line.imported,
                ),
            ];

  @override
  Widget build(BuildContext context) {
    // Open on the user's city: their live position, else their latest trip.
    final city = widget.showLocation || widget.start != null;
    final map = MapLibreMap(
      styleString: monochromeRoadStyle,
      initialCameraPosition: CameraPosition(
        target: widget.start ?? const LatLng(20, 0),
        zoom: city ? _minSnapZoom : 1,
      ),
      myLocationEnabled: widget.showLocation,
      myLocationTrackingMode: widget.showLocation
          ? MyLocationTrackingMode.tracking
          : MyLocationTrackingMode.none,
      onMapCreated: (controller) => _controller = controller,
      onStyleLoadedCallback: _addLayers,
      onCameraIdle: _onCameraIdle,
    );
    return Stack(
      children: [
        map,
        Positioned(
          left: 16,
          bottom: 28,
          child: ValueListenableBuilder(
            valueListenable: _coverage,
            builder: (context, c, _) {
              if (c == null || c.roadM <= 0) return const SizedBox.shrink();
              final pct = (100 * c.drivenM / c.roadM).clamp(0, 100).round();
              return Chip(
                label: Text(
                  '$pct% of roads in view · '
                  '${(c.drivenM / 1000).toStringAsFixed(1)} km driven '
                  '(${widget.period.label.toLowerCase()})',
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Loads the roads around whatever is on screen, once it leaves the area
  /// already loaded.
  Future<void> _onCameraIdle() async {
    final controller = _controller;
    if (controller == null || !_styleLoaded) return;
    final zoom = controller.cameraPosition?.zoom ?? 0;
    widget.onZoom(zoom);
    if (zoom < _minLoadZoom) return;

    final view = await controller.getVisibleRegion();
    final loaded = widget.loadedArea;
    if (loaded != null &&
        loaded.southwest.latitude <= view.southwest.latitude &&
        loaded.southwest.longitude <= view.southwest.longitude &&
        loaded.northeast.latitude >= view.northeast.latitude &&
        loaded.northeast.longitude >= view.northeast.longitude) {
      // The data is already here; only match tracks that just came into view.
      _matchNew();
      return;
    }
    // Otherwise the new data arrives through didUpdateWidget and renders then.
    final latMargin =
        (view.northeast.latitude - view.southwest.latitude) / 2;
    final lngMargin =
        (view.northeast.longitude - view.southwest.longitude) / 2;
    widget.onNeedArea(LatLngBounds(
      southwest: LatLng(view.southwest.latitude - latMargin,
          view.southwest.longitude - lngMargin),
      northeast: LatLng(view.northeast.latitude + latMargin,
          view.northeast.longitude + lngMargin),
    ));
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

  /// Added even when empty, so later loads only swap the data.
  Future<void> _addLayers() async {
    final controller = _controller;
    if (controller == null) return;

    await controller.addGeoJsonSource('driven', _geoJson(_composed()));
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
    // The camera may already have settled before the style finished loading.
    await _onCameraIdle();
  }
}
