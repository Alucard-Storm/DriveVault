import '../../core/utils/geo_utils.dart';
import '../database/app_database.dart';

/// Cluster radius for treating two trips as "the same route" — an
/// unvalidated guess, kept as one named, trivially tunable constant.
const double kRouteClusterRadiusM = 300.0;

/// A group of trips sharing (approximately) the same start and end point.
class RouteCluster {
  const RouteCluster({
    required this.trips,
    required this.repStartLat,
    required this.repStartLng,
    required this.repEndLat,
    required this.repEndLng,
  });

  final List<Trip> trips;

  /// Running centroid of member trips' start/end points — representative
  /// coordinates for display, not any single trip's exact endpoints.
  final double repStartLat;
  final double repStartLng;
  final double repEndLat;
  final double repEndLng;

  int get frequency => trips.length;

  double get averageDurationS =>
      trips.fold(0, (sum, t) => sum + t.durationS) / trips.length;

  Trip get fastestTrip =>
      trips.reduce((a, b) => a.durationS <= b.durationS ? a : b);

  Trip get slowestTrip =>
      trips.reduce((a, b) => a.durationS >= b.durationS ? a : b);
}

/// Greedy clustering of trips by proximity of their start/end points, using
/// [Trips.startLat/startLng/endLat/endLng] (trip-level, not the
/// high-frequency `TripPoints`). Deliberately privacy-agnostic — clustering
/// runs on raw coordinates since it's 100% local computation (no network,
/// no export); any privacy substitution (see [zoneContaining] in
/// `privacy_zone_engine.dart`) belongs at the display layer, not here.
class RouteInsightEngine {
  const RouteInsightEngine._();

  static List<RouteCluster> clusterRoutes(
    List<Trip> completedTrips, {
    double clusterRadiusM = kRouteClusterRadiusM,
  }) {
    final geolocated = completedTrips.where((t) =>
        t.startLat != null &&
        t.startLng != null &&
        t.endLat != null &&
        t.endLng != null).toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));

    final clusters = <_MutableCluster>[];

    for (final trip in geolocated) {
      _MutableCluster? match;
      for (final cluster in clusters) {
        final startDistanceM = haversineDistanceMeters(
          lat1: trip.startLat!,
          lng1: trip.startLng!,
          lat2: cluster.repStartLat,
          lng2: cluster.repStartLng,
        );
        final endDistanceM = haversineDistanceMeters(
          lat1: trip.endLat!,
          lng1: trip.endLng!,
          lat2: cluster.repEndLat,
          lng2: cluster.repEndLng,
        );
        if (startDistanceM <= clusterRadiusM &&
            endDistanceM <= clusterRadiusM) {
          match = cluster;
          break;
        }
      }

      if (match != null) {
        match.add(trip);
      } else {
        clusters.add(_MutableCluster(trip));
      }
    }

    return [for (final c in clusters) c.toRouteCluster()];
  }

  /// Clusters with at least [minFrequency] trips, most-frequent first.
  static List<RouteCluster> frequentRoutes(
    List<RouteCluster> clusters, {
    int minFrequency = 3,
  }) {
    final frequent =
        clusters.where((c) => c.frequency >= minFrequency).toList()
          ..sort((a, b) => b.frequency.compareTo(a.frequency));
    return frequent;
  }
}

/// Accumulates a running centroid as trips join, so [RouteInsightEngine]
/// doesn't need to re-average every member on every comparison.
class _MutableCluster {
  _MutableCluster(Trip first)
      : trips = [first],
        repStartLat = first.startLat!,
        repStartLng = first.startLng!,
        repEndLat = first.endLat!,
        repEndLng = first.endLng!;

  final List<Trip> trips;
  double repStartLat;
  double repStartLng;
  double repEndLat;
  double repEndLng;

  void add(Trip trip) {
    trips.add(trip);
    final n = trips.length;
    repStartLat += (trip.startLat! - repStartLat) / n;
    repStartLng += (trip.startLng! - repStartLng) / n;
    repEndLat += (trip.endLat! - repEndLat) / n;
    repEndLng += (trip.endLng! - repEndLng) / n;
  }

  RouteCluster toRouteCluster() => RouteCluster(
        trips: trips,
        repStartLat: repStartLat,
        repStartLng: repStartLng,
        repEndLat: repEndLat,
        repEndLng: repEndLng,
      );
}
