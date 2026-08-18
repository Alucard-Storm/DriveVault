import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';

final tripHistoryProvider = StreamProvider<List<Trip>>((ref) {
  return ref.watch(tripDaoProvider).watchAllTrips();
});

final tripByIdProvider = FutureProvider.family<Trip?, String>((ref, id) {
  return ref.watch(tripDaoProvider).getTripById(id);
});

final tripPointsProvider =
    FutureProvider.family<List<TripPoint>, String>((ref, tripId) {
  return ref.watch(tripDaoProvider).getTripPoints(tripId);
});
