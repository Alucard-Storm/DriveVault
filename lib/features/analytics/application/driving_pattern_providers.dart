import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/analytics/driving_pattern_engine.dart';
import 'analytics_providers.dart';

/// All four scoped the same way [allTripsProvider] already is — per active
/// vehicle, matching the rest of the Stats screen.
final hourOfDayDistributionProvider =
    FutureProvider<HourOfDayDistribution>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return DrivingPatternEngine.hourOfDayDistribution(trips);
});

final dayOfWeekDistributionProvider =
    FutureProvider<DayOfWeekDistribution>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return DrivingPatternEngine.dayOfWeekDistribution(trips);
});

final weekdayVsWeekendProvider =
    FutureProvider<WeekdayWeekendComparison>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return DrivingPatternEngine.weekdayVsWeekend(trips);
});

final tripLengthProfileProvider = FutureProvider<TripLengthProfile>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return DrivingPatternEngine.tripLengthProfile(trips);
});
