import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/analytics/driving_pattern_engine.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../application/driving_pattern_providers.dart';

class DrivingPatternsScreen extends ConsumerWidget {
  const DrivingPatternsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hourly = ref.watch(hourOfDayDistributionProvider);
    final weekdayVsWeekend = ref.watch(weekdayVsWeekendProvider);
    final lengthProfile = ref.watch(tripLengthProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Driving Patterns')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader('Time of Day'),
          hourly.when(
            data: (dist) => SizedBox(
              height: 160,
              child: _HourOfDayChart(distribution: dist),
            ),
            loading: () => const SizedBox(
                height: 160, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('Could not load: $e'),
          ),
          const SizedBox(height: 24),
          const SectionHeader('Weekday vs. Weekend'),
          weekdayVsWeekend.when(
            data: (c) => GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
              childAspectRatio: 2.4,
              children: [
                StatTile(
                    label: 'Avg Weekday Distance',
                    value: formatDistanceKm(c.avgDistanceMWeekday)),
                StatTile(
                    label: 'Avg Weekend Distance',
                    value: formatDistanceKm(c.avgDistanceMWeekend)),
                StatTile(
                    label: 'Avg Weekday Duration',
                    value: formatDuration(c.avgDurationSWeekday.round())),
                StatTile(
                    label: 'Avg Weekend Duration',
                    value: formatDuration(c.avgDurationSWeekend.round())),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load: $e'),
          ),
          const SizedBox(height: 24),
          const SectionHeader('Trip Length'),
          lengthProfile.when(
            data: (p) => GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
              childAspectRatio: 2.4,
              children: [
                StatTile(
                    label: 'Average Distance',
                    value: formatDistanceKm(p.averageDistanceM)),
                StatTile(
                    label: 'Median Distance',
                    value: formatDistanceKm(p.medianDistanceM)),
                StatTile(
                    label: 'Average Duration',
                    value: formatDuration(p.averageDurationS.round())),
              ],
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load: $e'),
          ),
        ],
      ),
    );
  }
}

class _HourOfDayChart extends StatelessWidget {
  const _HourOfDayChart({required this.distribution});

  final HourOfDayDistribution distribution;

  @override
  Widget build(BuildContext context) {
    final counts = distribution.tripCountByHour;
    final maxCount = counts.values.fold(0, (m, c) => c > m ? c : m);

    return BarChart(
      BarChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        maxY: maxCount == 0 ? 1 : maxCount.toDouble(),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 3,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  DateFormat.j().format(DateTime(2000, 1, 1, value.toInt())),
                  style: AppTheme.metricLabel,
                ),
              ),
            ),
          ),
        ),
        barGroups: [
          for (var h = 0; h < 24; h++)
            BarChartGroupData(x: h, barRods: [
              BarChartRodData(
                toY: (counts[h] ?? 0).toDouble(),
                color: AppColors.chartSeries[0],
                width: 6,
                borderRadius: BorderRadius.circular(2),
              ),
            ]),
        ],
      ),
    );
  }
}
