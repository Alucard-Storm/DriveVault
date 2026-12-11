import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../services/analytics/analytics_engine.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../vehicles/application/vehicle_providers.dart';
import '../application/analytics_providers.dart';
import 'driving_patterns_screen.dart';
import 'route_insights_screen.dart';
import 'year_recap_screen.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(statsPeriodProvider);
    // These stats are scoped to the active vehicle (allTripsProvider filters
    // by it) — name the vehicle in the title so switching doesn't silently
    // change what "Stats" means without the user noticing.
    final activeVehicleName = ref.watch(activeVehicleProvider).value?.name;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          title: Text(
            activeVehicleName == null ? 'Stats' : 'Stats · $activeVehicleName',
          ),
          floating: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.auto_awesome_outlined),
              tooltip: 'Year recap',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const YearRecapScreen()),
              ),
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<StatsPeriod>(
              segments: const [
                ButtonSegment(value: StatsPeriod.day, label: Text('Day')),
                ButtonSegment(value: StatsPeriod.month, label: Text('Month')),
                ButtonSegment(value: StatsPeriod.year, label: Text('Year')),
                ButtonSegment(
                    value: StatsPeriod.lifetime, label: Text('Lifetime')),
              ],
              selected: {period},
              onSelectionChanged: (selection) => ref
                  .read(statsPeriodProvider.notifier)
                  .state = selection.first,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverToBoxAdapter(
            child: switch (period) {
              StatsPeriod.day => const _DayStatsView(),
              StatsPeriod.month => const _MonthStatsView(),
              StatsPeriod.year => const _YearStatsView(),
              StatsPeriod.lifetime => const _LifetimeStatsView(),
            },
          ),
        ),
      ],
    );
  }
}

class _DayStatsView extends ConsumerWidget {
  const _DayStatsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dayStatsProvider);
    return stats.when(
      data: (day) {
        final avgSpeedMps = day.durationS == 0 ? 0.0 : day.distanceM / day.durationS;
        return _StatGrid(tiles: [
          StatTile(label: 'Distance', value: formatDistanceKm(day.distanceM)),
          StatTile(label: 'Trips', value: '${day.tripCount}'),
          StatTile(
              label: 'Driving Time', value: formatDuration(day.durationS)),
          StatTile(
              label: 'Average Speed', value: formatSpeedKmh(avgSpeedMps)),
          StatTile(
              label: 'Maximum Speed', value: formatSpeedKmh(day.maxSpeedMps)),
        ]);
      },
      loading: () => const _Loading(),
      error: (e, _) => _Error('$e'),
    );
  }
}

class _MonthStatsView extends ConsumerWidget {
  const _MonthStatsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(currentMonthStatsProvider);
    return stats.when(
      data: (month) => _StatGrid(tiles: [
        StatTile(
            label: 'Total Distance',
            value: formatDistanceKm(month.totalDistanceM)),
        StatTile(
            label: 'Total Driving Time',
            value: formatDuration(month.totalDurationS)),
        StatTile(label: 'Trips', value: '${month.tripCount}'),
        StatTile(
            label: 'Avg Trip Distance',
            value: formatDistanceKm(month.averageTripDistanceM)),
        StatTile(
          label: 'Most Active Day',
          value: month.mostActiveDay == null
              ? '—'
              : DateFormat.MMMd().format(month.mostActiveDay!.day),
        ),
        StatTile(
          label: 'Longest Trip',
          value: month.longestTrip == null
              ? '—'
              : formatDistanceKm(month.longestTrip!.distanceM),
        ),
      ]),
      loading: () => const _Loading(),
      error: (e, _) => _Error('$e'),
    );
  }
}

class _YearStatsView extends ConsumerWidget {
  const _YearStatsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(currentYearStatsProvider);
    return stats.when(
      data: (year) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StatGrid(tiles: [
            StatTile(
                label: 'Total Distance',
                value: formatDistanceKm(year.totalDistanceM)),
            StatTile(
                label: 'Total Driving Time',
                value: formatDuration(year.totalDurationS)),
            StatTile(label: 'Total Trips', value: '${year.tripCount}'),
            StatTile(
              label: 'Longest Journey',
              value: year.longestTrip == null
                  ? '—'
                  : formatDistanceKm(year.longestTrip!.distanceM),
            ),
          ]),
          const SizedBox(height: 24),
          const SectionHeader('Monthly Distance'),
          SizedBox(
              height: 180, child: _MonthlyDistanceChart(year: year)),
          const SizedBox(height: 24),
          const SectionHeader('Monthly Driving Time'),
          SizedBox(
              height: 180, child: _MonthlyDrivingTimeChart(year: year)),
        ],
      ),
      loading: () => const _Loading(),
      error: (e, _) => _Error('$e'),
    );
  }
}

class _LifetimeStatsView extends ConsumerWidget {
  const _LifetimeStatsView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(lifetimeStatsProvider);
    final records = ref.watch(personalRecordsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        stats.when(
          data: (lifetime) => _StatGrid(tiles: [
            StatTile(
                label: 'Total Distance',
                value: formatDistanceKm(lifetime.totalDistanceM)),
            StatTile(
                label: 'Total Driving Time',
                value: formatDuration(lifetime.totalDurationS)),
            StatTile(label: 'Total Trips', value: '${lifetime.tripCount}'),
            StatTile(
              label: 'Longest Trip',
              value: lifetime.longestTrip == null
                  ? '—'
                  : formatDistanceKm(lifetime.longestTrip!.distanceM),
            ),
          ]),
          loading: () => const _Loading(),
          error: (e, _) => _Error('$e'),
        ),
        const SizedBox(height: 24),
        const SectionHeader('Personal Records'),
        records.when(
          data: (r) => _StatGrid(tiles: [
            StatTile(
                label: 'Highest Recorded Speed',
                value: formatSpeedKmh(r.highestRecordedSpeedMps)),
            StatTile(
              label: 'Longest Trip',
              value: r.longestTrip == null
                  ? '—'
                  : formatDistanceKm(r.longestTrip!.distanceM),
            ),
            StatTile(
              label: 'Most Distance in One Day',
              value: r.mostDistanceInOneDay == null
                  ? '—'
                  : formatDistanceKm(r.mostDistanceInOneDay!.distanceM),
            ),
            StatTile(
              label: 'Most Distance in One Month',
              value: r.mostDistanceInOneMonth == null
                  ? '—'
                  : formatDistanceKm(r.mostDistanceInOneMonth!.totalDistanceM),
            ),
            StatTile(
              label: 'Most Active Month',
              value: r.mostActiveMonth == null
                  ? '—'
                  : DateFormat.MMMM()
                      .format(DateTime(2000, r.mostActiveMonth!.month)),
            ),
          ]),
          loading: () => const _Loading(),
          error: (e, _) => _Error('$e'),
        ),
        const SizedBox(height: 24),
        Card(
          child: ListTile(
            leading: const Icon(Icons.route_outlined, color: AppColors.accent),
            title: const Text('Frequent Routes'),
            subtitle: const Text('Routes you drive again and again'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RouteInsightsScreen()),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.insights_outlined, color: AppColors.accent),
            title: const Text('Driving Patterns'),
            subtitle: const Text('When and how far you typically drive'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DrivingPatternsScreen()),
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthlyDistanceChart extends StatelessWidget {
  const _MonthlyDistanceChart({required this.year});

  final YearStats year;

  @override
  Widget build(BuildContext context) {
    return BarChart(
      BarChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  DateFormat.MMM().format(DateTime(2000, value.toInt() + 1)),
                  style: AppTheme.metricLabel,
                ),
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < 12; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: year.monthlyBreakdown[i].totalDistanceM / 1000,
                color: AppColors.chartSeries[0],
                width: 12,
                borderRadius: BorderRadius.circular(2),
              ),
            ]),
        ],
      ),
    );
  }
}

class _MonthlyDrivingTimeChart extends StatelessWidget {
  const _MonthlyDrivingTimeChart({required this.year});

  final YearStats year;

  @override
  Widget build(BuildContext context) {
    return LineChart(
      LineChartData(
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  DateFormat.MMM().format(DateTime(2000, value.toInt() + 1)),
                  style: AppTheme.metricLabel,
                ),
              ),
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < 12; i++)
                FlSpot(
                    i.toDouble(), year.monthlyBreakdown[i].totalDurationS / 3600),
            ],
            color: AppColors.chartSeries[1],
            barWidth: 2,
            isCurved: false,
            dotData: const FlDotData(show: false),
          ),
        ],
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 20,
      crossAxisSpacing: 20,
      childAspectRatio: 2.4,
      children: tiles,
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class _Error extends StatelessWidget {
  const _Error(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Text('Could not load stats: $message');
}
