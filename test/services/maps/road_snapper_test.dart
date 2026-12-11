import 'package:drivevault/services/maps/road_snapper.dart';
import 'package:flutter_test/flutter_test.dart';

// 0.001° of latitude is about 111 m. Synthetic roads only.
// One road runs east along lat 10.000, then another north along lng 20.010.
final _east = <Pt>[for (var i = 0; i <= 10; i++) (10.0, 20.0 + i * 0.001)];
final _north = <Pt>[for (var i = 0; i <= 10; i++) (10.0 + i * 0.001, 20.010)];

bool _onRoad(Pt p) =>
    (p.$1 - 10.0).abs() < 1e-5 || (p.$2 - 20.010).abs() < 1e-5;

void main() {
  test('a sparse, noisy track follows the road around the corner', () {
    final snapper = RoadSnapper([_east, _north]);
    // Every ~300 m, a few metres off the road, with the corner in between.
    final track = <Pt>[
      (10.00005, 20.000),
      (10.00006, 20.003),
      (10.00004, 20.006),
      (10.00005, 20.0095),
      (10.003, 20.01005),
      (10.006, 20.00995),
    ];
    final lines = snapper.snap(track);
    expect(lines, hasLength(1));
    expect(lines.single.every(_onRoad), isTrue);
    // It passes through the corner instead of cutting across it.
    expect(
      lines.single.any((p) => (p.$1 - 10.0).abs() < 1e-5 && (p.$2 - 20.010).abs() < 1e-5),
      isTrue,
    );
  });

  test('a point far from any road is dropped and breaks the line', () {
    final snapper = RoadSnapper([_east]);
    final lines = snapper.snap([
      (10.0, 20.000),
      (10.0, 20.002),
      (10.01, 20.003), // about 1 km north of the road
      (10.0, 20.006),
      (10.0, 20.008),
    ]);
    expect(lines, hasLength(2));
  });

  test('roads that do not connect are never joined', () {
    final snapper = RoadSnapper([_east, [(10.02, 20.0), (10.02, 20.01)]]);
    final lines = snapper.snap([(10.0, 20.005), (10.02, 20.005)]);
    expect(lines, isEmpty);
  });

  test('reads LineString and MultiLineString features, lng/lat to lat/lng', () {
    final roads = roadLinesFromFeatures([
      {
        'geometry': {
          'type': 'LineString',
          'coordinates': [[20.0, 10.0], [20.1, 10.1]],
        },
      },
      {
        'geometry': {
          'type': 'MultiLineString',
          'coordinates': [
            [[21.0, 11.0], [21.1, 11.1]],
            [[22.0, 12.0], [22.1, 12.1]],
          ],
        },
      },
      {'geometry': {'type': 'Point', 'coordinates': [1.0, 2.0]}},
    ]);
    expect(roads, [
      [(10.0, 20.0), (10.1, 20.1)],
      [(11.0, 21.0), (11.1, 21.1)],
      [(12.0, 22.0), (12.1, 22.1)],
    ]);
  });

  test('coverage counts each driven piece of road once', () {
    // A straight road ~1.1 km long; drive the first half, twice.
    final road = [for (var i = 0; i <= 10; i++) (10.0 + i * 0.001, 20.0)];
    final snapper = RoadSnapper([road]);
    final half = snapper.snap([road[0], road[5]]);
    const whole = (9.0, 19.0, 11.0, 21.0);

    final once = snapper.coverage(half, whole);
    final twice = snapper.coverage([...half, ...half], whole);
    expect(once.roadM, closeTo(1112, 25));
    expect(once.drivenM / once.roadM, closeTo(0.5, 0.03));
    expect(twice.drivenM, once.drivenM);
  });

  test('coverage only looks inside the view', () {
    final road = [for (var i = 0; i <= 10; i++) (10.0 + i * 0.001, 20.0)];
    final snapper = RoadSnapper([road]);
    final all = snapper.snap([road.first, road.last]);
    // A view holding only the first half of the road.
    final c = snapper.coverage(all, (9.9, 19.9, 10.005, 20.1));
    expect(c.drivenM / c.roadM, closeTo(1.0, 0.01));
    expect(c.roadM, closeTo(556, 25));
  });
}
