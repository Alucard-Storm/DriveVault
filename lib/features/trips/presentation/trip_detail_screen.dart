import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../core/constants/map_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/analytics/trip_series.dart';
import '../../../services/database/app_database.dart';
import '../../../services/export/trip_export_service.dart';
import '../../../services/import/google_timeline_importer.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../application/trip_history_providers.dart';

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripByIdProvider(tripId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: 'Export',
            onPressed: () => _showExportSheet(context, ref, tripId),
          ),
        ],
      ),
      body: trip.when(
        data: (t) {
          if (t == null) {
            return const Center(child: Text('Trip not found'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                DateFormat.yMMMMd().add_jm().format(t.startedAt),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              if (isImportedTrip(t))
                const Text('Imported from Google Timeline',
                    style: TextStyle(color: AppColors.onSurfaceMuted)),
              const SizedBox(height: 8),
              _NarrativeSection(tripId: tripId),
              const SizedBox(height: 24),
              _TripPointsSection(tripId: tripId),
              const SizedBox(height: 24),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 20,
                crossAxisSpacing: 20,
                childAspectRatio: 2.4,
                children: [
                  StatTile(
                      label: 'Distance', value: formatDistanceKm(t.distanceM)),
                  StatTile(
                      label: 'Duration', value: formatDuration(t.durationS)),
                  StatTile(
                      label: 'Average Speed',
                      value: formatSpeedKmh(t.averageSpeedMps)),
                  if (!isImportedTrip(t)) ...[
                  StatTile(
                      label: 'Moving Time',
                      value: formatDuration(t.movingDurationS)),
                  StatTile(
                      label: 'Stopped Time',
                      value: formatDuration(t.stoppedDurationS)),
                  StatTile(
                      label: 'Maximum Speed',
                      value: formatSpeedKmh(t.maximumSpeedMps)),
                  ],
                ],
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load trip: $e')),
      ),
    );
  }
}

Future<void> _showExportSheet(
  BuildContext context,
  WidgetRef ref,
  String tripId,
) async {
  final format = await showModalBottomSheet<ExportFormat>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.route_outlined),
            title: const Text('Export as GPX'),
            onTap: () => Navigator.of(context).pop(ExportFormat.gpx),
          ),
          ListTile(
            leading: const Icon(Icons.data_object),
            title: const Text('Export as JSON'),
            onTap: () => Navigator.of(context).pop(ExportFormat.json),
          ),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Export as CSV'),
            onTap: () => Navigator.of(context).pop(ExportFormat.csv),
          ),
        ],
      ),
    ),
  );
  if (format == null) return;

  final trip = await ref.read(tripByIdProvider(tripId).future);
  if (trip == null) return;
  final points = await ref.read(redactedTripPointsProvider(tripId).future);
  await exportAndShare(trip, points, format);
}

/// A short templated description of the trip, above the numeric stat grid
/// — narrative before numbers, matching a driving journal's framing rather
/// than a raw data dump.
class _NarrativeSection extends ConsumerWidget {
  const _NarrativeSection({required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final narrative = ref.watch(tripNarrativeProvider(tripId));

    return narrative.when(
      data: (n) {
        if (n == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              n.headline,
              style: const TextStyle(
                  fontSize: 15, color: AppColors.onSurfaceMuted),
            ),
            for (final detail in n.details)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(detail,
                    style: const TextStyle(color: AppColors.onSurfaceMuted)),
              ),
          ],
        );
      },
      // Purely supplementary — a failure here shouldn't block the rest of
      // the trip detail screen.
      loading: () => const SizedBox.shrink(),
      error: (e, _) => const SizedBox.shrink(),
    );
  }
}

/// Route map, speed graph, and elevation profile — all derived from this
/// trip's stored GPS points, so they're grouped behind one provider watch.
class _TripPointsSection extends ConsumerWidget {
  const _TripPointsSection({required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final points = ref.watch(redactedTripPointsProvider(tripId));

    return points.when(
      data: (tripPoints) {
        // Length check runs on the already-redacted list, so a trip fully
        // inside a privacy zone correctly shows nothing rather than
        // reaching boundsFor([])/route.first on an empty list.
        if (tripPoints.length < 2) {
          // Nothing meaningful to draw for an aborted/very-short recording.
          return const SizedBox.shrink();
        }
        final speeds = speedSeries(tripPoints);
        final elevations = elevationSeries(tripPoints);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader('Route'),
            SizedBox(
              height: 240,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _RouteMap(points: tripPoints),
              ),
            ),
            if (speeds.isNotEmpty) ...[
              const SizedBox(height: 24),
              const SectionHeader('Speed'),
              SizedBox(height: 160, child: _SpeedChart(samples: speeds)),
            ],
            if (elevations.isNotEmpty) ...[
              const SizedBox(height: 24),
              const SectionHeader('Elevation'),
              SizedBox(
                  height: 160, child: _ElevationChart(samples: elevations)),
            ],
          ],
        );
      },
      loading: () => const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      ),
      // Route/graphs are a bonus on top of the stat grid below — a failure
      // here shouldn't block the rest of the trip detail screen.
      error: (e, _) => const SizedBox.shrink(),
    );
  }
}

class _RouteMap extends StatefulWidget {
  const _RouteMap({required this.points});

  final List<TripPoint> points;

  @override
  State<_RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<_RouteMap> {
  MapLibreMapController? _controller;

  @override
  Widget build(BuildContext context) {
    final route = routeCoordinates(widget.points);
    return MapLibreMap(
      styleString: openFreeMapLibertyStyle,
      initialCameraPosition: CameraPosition(target: route.first, zoom: 12),
      onMapCreated: (controller) => _controller = controller,
      onStyleLoadedCallback: () async {
        final controller = _controller;
        if (controller == null) return;
        await controller.addLine(LineOptions(
          geometry: route,
          lineColor: '#3DD9C7', // AppColors.accent
          lineWidth: 3.0,
          lineOpacity: 0.9,
        ));
        await controller.addCircle(CircleOptions(
          geometry: route.first,
          circleColor: '#3DD9C7', // AppColors.accent
          circleRadius: 6,
        ));
        await controller.addCircle(CircleOptions(
          geometry: route.last,
          circleColor: '#E0524A', // AppColors.stop
          circleRadius: 6,
        ));
        await controller.animateCamera(CameraUpdate.newLatLngBounds(
          boundsFor(route),
          left: 32,
          top: 32,
          right: 32,
          bottom: 32,
        ));
      },
    );
  }
}

class _SpeedChart extends StatelessWidget {
  const _SpeedChart({required this.samples});

  final List<SpeedSample> samples;

  @override
  Widget build(BuildContext context) {
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(
          leftTitles: AxisTitles(),
          topTitles: AxisTitles(),
          rightTitles: AxisTitles(),
          bottomTitles: AxisTitles(),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (final s in samples)
                FlSpot(s.distanceIntoTripM / 1000, s.speedMps * 3.6),
            ],
            color: AppColors.chartSeries[0],
            barWidth: 2,
            isCurved: false,
            dotData: const FlDotData(show: false),
          ),
        ],
      ),
    );
  }
}

class _ElevationChart extends StatelessWidget {
  const _ElevationChart({required this.samples});

  final List<ElevationSample> samples;

  @override
  Widget build(BuildContext context) {
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(
          leftTitles: AxisTitles(),
          topTitles: AxisTitles(),
          rightTitles: AxisTitles(),
          bottomTitles: AxisTitles(),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (final s in samples)
                FlSpot(s.distanceIntoTripM / 1000, s.altitudeM),
            ],
            color: AppColors.chartSeries[0],
            barWidth: 2,
            isCurved: false,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.chartElevationFill,
            ),
          ),
        ],
      ),
    );
  }
}
