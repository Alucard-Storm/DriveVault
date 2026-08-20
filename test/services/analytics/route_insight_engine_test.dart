import 'package:drivevault/services/analytics/route_insight_engine.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip({
  required String id,
  required DateTime startedAt,
  double? startLat,
  double? startLng,
  double? endLat,
  double? endLng,
  int durationS = 600,
}) {
  return Trip(
    id: id,
    vehicleId: 'vehicle-1',
    startedAt: startedAt,
    endedAt: startedAt.add(Duration(seconds: durationS)),
    distanceM: 5000,
    durationS: durationS,
    movingDurationS: durationS,
    stoppedDurationS: 0,
    averageSpeedMps: 5000 / durationS,
    maximumSpeedMps: 20,
    startLat: startLat,
    startLng: startLng,
    endLat: endLat,
    endLng: endLng,
    createdAt: startedAt,
  );
}

void main() {
  group('RouteInsightEngine.clusterRoutes', () {
    test('near-identical start/end points cluster together', () {
      final trips = [
        _trip(
          id: '1',
          startedAt: DateTime(2026, 3, 1, 8),
          startLat: 51.5000,
          startLng: -0.1000,
          endLat: 51.5100,
          endLng: -0.1100,
        ),
        _trip(
          id: '2',
          startedAt: DateTime(2026, 3, 2, 8),
          startLat: 51.5001,
          startLng: -0.1001,
          endLat: 51.5101,
          endLng: -0.1101,
        ),
      ];

      final clusters = RouteInsightEngine.clusterRoutes(trips);

      expect(clusters, hasLength(1));
      expect(clusters.single.frequency, 2);
    });

    test('clearly different endpoints stay in separate clusters', () {
      final trips = [
        _trip(
          id: '1',
          startedAt: DateTime(2026, 3, 1, 8),
          startLat: 51.50,
          startLng: -0.10,
          endLat: 51.51,
          endLng: -0.11,
        ),
        _trip(
          id: '2',
          startedAt: DateTime(2026, 3, 2, 8),
          startLat: 40.71,
          startLng: -74.00,
          endLat: 40.75,
          endLng: -73.98,
        ),
      ];

      final clusters = RouteInsightEngine.clusterRoutes(trips);

      expect(clusters, hasLength(2));
    });

    test('trips missing geolocation are excluded from clustering', () {
      final trips = [
        _trip(id: '1', startedAt: DateTime(2026, 3, 1, 8)),
        _trip(
          id: '2',
          startedAt: DateTime(2026, 3, 2, 8),
          startLat: 51.50,
          startLng: -0.10,
          endLat: 51.51,
          endLng: -0.11,
        ),
      ];

      final clusters = RouteInsightEngine.clusterRoutes(trips);

      expect(clusters, hasLength(1));
      expect(clusters.single.trips.single.id, '2');
    });

    test('a trip just inside the cluster radius joins; just outside starts '
        'a new cluster', () {
      // 1 degree latitude ~ 111,320m. 0.0025 deg ~ 278m (inside 300m);
      // 0.003 deg ~ 334m (outside).
      final base = _trip(
        id: 'base',
        startedAt: DateTime(2026, 3, 1, 8),
        startLat: 0,
        startLng: 0,
        endLat: 1,
        endLng: 0,
      );
      final justInside = _trip(
        id: 'inside',
        startedAt: DateTime(2026, 3, 2, 8),
        startLat: 0.0025,
        startLng: 0,
        endLat: 1,
        endLng: 0,
      );
      final justOutside = _trip(
        id: 'outside',
        startedAt: DateTime(2026, 3, 3, 8),
        startLat: 0.01,
        startLng: 0,
        endLat: 1,
        endLng: 0,
      );

      final clusters =
          RouteInsightEngine.clusterRoutes([base, justInside, justOutside]);

      expect(clusters, hasLength(2));
      final byFrequency = [...clusters]
        ..sort((a, b) => b.frequency.compareTo(a.frequency));
      expect(byFrequency.first.frequency, 2);
      expect(byFrequency.first.trips.map((t) => t.id),
          containsAll(['base', 'inside']));
    });
  });

  group('RouteInsightEngine.frequentRoutes', () {
    test('filters out clusters below minFrequency and sorts descending', () {
      const clusterA = RouteCluster(
        trips: [],
        repStartLat: 0,
        repStartLng: 0,
        repEndLat: 0,
        repEndLng: 0,
      );
      // Build clusters with explicit frequency via trip lists instead,
      // since `frequency` is derived from `trips.length`.
      final frequentCluster = RouteCluster(
        trips: List.generate(
          4,
          (i) => _trip(
            id: 'f$i',
            startedAt: DateTime(2026, 3, 1 + i),
            startLat: 0,
            startLng: 0,
            endLat: 1,
            endLng: 0,
          ),
        ),
        repStartLat: 0,
        repStartLng: 0,
        repEndLat: 1,
        repEndLng: 0,
      );
      final rareCluster = RouteCluster(
        trips: [
          _trip(
            id: 'r1',
            startedAt: DateTime(2026, 3, 10),
            startLat: 5,
            startLng: 5,
            endLat: 6,
            endLng: 6,
          ),
        ],
        repStartLat: 5,
        repStartLng: 5,
        repEndLat: 6,
        repEndLng: 6,
      );

      final result = RouteInsightEngine.frequentRoutes(
        [rareCluster, frequentCluster, clusterA],
        minFrequency: 3,
      );

      expect(result, hasLength(1));
      expect(result.single, frequentCluster);
    });
  });

  group('RouteCluster', () {
    test('fastestTrip and slowestTrip pick the shortest/longest duration',
        () {
      final cluster = RouteCluster(
        trips: [
          _trip(id: 'slow', startedAt: DateTime(2026, 3, 1), durationS: 1200),
          _trip(id: 'fast', startedAt: DateTime(2026, 3, 2), durationS: 400),
          _trip(id: 'mid', startedAt: DateTime(2026, 3, 3), durationS: 800),
        ],
        repStartLat: 0,
        repStartLng: 0,
        repEndLat: 0,
        repEndLng: 0,
      );

      expect(cluster.fastestTrip.id, 'fast');
      expect(cluster.slowestTrip.id, 'slow');
      expect(cluster.averageDurationS, closeTo(800, 0.01));
    });
  });
}
