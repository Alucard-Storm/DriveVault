import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../services/analytics/analytics_engine.dart';
import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';
import '../../vehicles/application/vehicle_providers.dart';

enum StatsPeriod { day, month, year, lifetime }

final statsPeriodProvider = StateProvider<StatsPeriod>((ref) => StatsPeriod.day);

/// All completed trips for the primary vehicle. A plain (non-reactive-watch)
/// FutureProvider, matching the existing `dashboardSummaryProvider` pattern.
final allTripsProvider = FutureProvider<List<Trip>>((ref) async {
  final vehicle = await ref.watch(primaryVehicleProvider.future);
  final trips = await ref
      .watch(tripDaoProvider)
      .getAllTrips(vehicleId: vehicle?.id);
  return AnalyticsEngine.completedOnly(trips);
});

final dayStatsProvider = FutureProvider<DayStats>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return AnalyticsEngine.statsForDay(trips, DateTime.now());
});

final currentMonthStatsProvider = FutureProvider<MonthStats>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  final now = DateTime.now();
  return AnalyticsEngine.statsForMonth(trips, now.year, now.month);
});

final currentYearStatsProvider = FutureProvider<YearStats>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return AnalyticsEngine.statsForYear(trips, DateTime.now().year);
});

final lifetimeStatsProvider = FutureProvider<LifetimeStats>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return AnalyticsEngine.lifetimeStats(trips);
});

final personalRecordsProvider = FutureProvider<PersonalRecords>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return AnalyticsEngine.computeRecords(trips);
});
