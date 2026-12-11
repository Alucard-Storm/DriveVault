import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/analytics/year_recap.dart';
import '../../../services/import/google_timeline_importer.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../vehicles/application/vehicle_providers.dart';
import '../application/analytics_providers.dart';

/// "Your year in driving": headline numbers for one year, shareable as an
/// image. The image holds totals only, never routes or places.
class YearRecapScreen extends ConsumerStatefulWidget {
  const YearRecapScreen({super.key});

  @override
  ConsumerState<YearRecapScreen> createState() => _YearRecapScreenState();
}

class _YearRecapScreenState extends ConsumerState<YearRecapScreen> {
  final _cardKey = GlobalKey();
  int? _year;

  Future<void> _share(int year) async {
    final boundary =
        _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) return;
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile.fromData(
          png.buffer.asUint8List(),
          mimeType: 'image/png',
          name: 'drivevault-$year.png',
        ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final trips = ref.watch(allTripsProvider);
    final vehicle = ref.watch(activeVehicleProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Year recap')),
      body: trips.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load trips: $e')),
        data: (all) {
          final years = {for (final t in all) t.startedAt.year}.toList()
            ..sort((a, b) => b.compareTo(a));
          if (years.isEmpty) {
            return const Center(
              child: Text('Drive or import some trips to see your recap.',
                  style: TextStyle(color: AppColors.onSurfaceMuted)),
            );
          }
          final year = years.contains(_year) ? _year! : years.first;
          final recap = buildYearRecap(all, year);
          final imported = all
              .where((t) => t.startedAt.year == year && isImportedTrip(t))
              .length;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (years.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (final y in years)
                        ButtonSegment(value: y, label: Text('$y')),
                    ],
                    selected: {year},
                    onSelectionChanged: (s) => setState(() => _year = s.first),
                  ),
                ),
              RepaintBoundary(
                key: _cardKey,
                child: _RecapCard(
                  recap: recap,
                  vehicleName: vehicle?.name,
                  imported: imported,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => _share(year),
                icon: const Icon(Icons.ios_share),
                label: const Text('Share as image'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RecapCard extends StatelessWidget {
  const _RecapCard({
    required this.recap,
    required this.vehicleName,
    required this.imported,
  });

  final YearRecap recap;
  final String? vehicleName;
  final int imported;

  @override
  Widget build(BuildContext context) {
    final longest = recap.longestTrip;
    final month = recap.busiestMonth == null
        ? '—'
        : DateFormat.MMMM().format(DateTime(recap.year, recap.busiestMonth!));
    final weekday = recap.busiestWeekday == null
        // 2024-01-01 was a Monday.
        ? '—'
        : DateFormat.EEEE().format(DateTime(2024, 1, recap.busiestWeekday!));

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${recap.year} in driving',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          if (vehicleName != null)
            Text(vehicleName!,
                style: const TextStyle(color: AppColors.onSurfaceMuted)),
          const SizedBox(height: 24),
          Text(formatDistanceKm(recap.distanceM),
              style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent)),
          Text(
              '${recap.tripCount} trips · ${recap.daysDriven} days · '
              '${formatDuration(recap.durationS)} on the road',
              style: const TextStyle(color: AppColors.onSurfaceMuted)),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: StatTile(label: 'Busiest month', value: month)),
            Expanded(child: StatTile(label: 'Busiest day', value: weekday)),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: StatTile(
                  label: 'Longest trip',
                  value: longest == null
                      ? '—'
                      : formatDistanceKm(longest.distanceM)),
            ),
            Expanded(
              child: StatTile(
                  label: 'Top speed',
                  value: recap.topSpeedMps == null
                      ? '—'
                      : formatSpeedKmh(recap.topSpeedMps!)),
            ),
          ]),
          const SizedBox(height: 24),
          Text(
            imported > 0
                ? 'Includes $imported imported drives. Stored on this phone.'
                : 'Stored on this phone.',
            style: const TextStyle(
                fontSize: 12, color: AppColors.onSurfaceMuted),
          ),
        ],
      ),
    );
  }
}
