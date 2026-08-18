import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../services/database/daos/trip_dao.dart';
import '../../../shared/providers/database_provider.dart';

class DashboardSummaries {
  const DashboardSummaries({required this.today, required this.thisMonth});

  final TripSummary today;
  final TripSummary thisMonth;
}

final dashboardSummaryProvider = FutureProvider<DashboardSummaries>((ref) async {
  final dao = ref.watch(tripDaoProvider);
  final now = DateTime.now();
  final startOfToday = DateTime(now.year, now.month, now.day);
  final startOfMonth = DateTime(now.year, now.month, 1);
  final rangeEnd = now.add(const Duration(days: 1));

  final today = await dao.summaryForRange(startOfToday, rangeEnd);
  final thisMonth = await dao.summaryForRange(startOfMonth, rangeEnd);
  return DashboardSummaries(today: today, thisMonth: thisMonth);
});

final recentTripsProvider = StreamProvider<List<Trip>>((ref) {
  return ref.watch(tripDaoProvider).watchRecentTrips(5);
});
