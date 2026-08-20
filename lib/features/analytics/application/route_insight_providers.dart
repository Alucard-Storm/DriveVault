import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/analytics/route_insight_engine.dart';
import 'analytics_providers.dart';

/// All route clusters for the active vehicle, in no particular order.
/// Scoped the same way [allTripsProvider] already is — per active vehicle,
/// not lifetime-across-all-vehicles.
final routeClustersProvider = FutureProvider<List<RouteCluster>>((ref) async {
  final trips = await ref.watch(allTripsProvider.future);
  return RouteInsightEngine.clusterRoutes(trips);
});

/// Clusters with at least 3 trips, most-frequent first — the "Frequent
/// Routes" screen's actual list.
final frequentRouteClustersProvider =
    FutureProvider<List<RouteCluster>>((ref) async {
  final clusters = await ref.watch(routeClustersProvider.future);
  return RouteInsightEngine.frequentRoutes(clusters);
});
