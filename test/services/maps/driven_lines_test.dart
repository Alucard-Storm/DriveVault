import 'dart:convert';

import 'package:drivevault/core/constants/map_constants.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/features/map/presentation/road_map_screen.dart';
import 'package:drivevault/services/maps/driven_lines.dart';
import 'package:flutter_test/flutter_test.dart';

Trip _trip(String id, {bool finished = true}) => Trip(
  id: id,
  vehicleId: 'v',
  startedAt: DateTime(2024),
  endedAt: finished ? DateTime(2024) : null,
  distanceM: 0,
  durationS: 0,
  movingDurationS: 0,
  stoppedDurationS: 0,
  averageSpeedMps: 0,
  maximumSpeedMps: 0,
  createdAt: DateTime(2024),
);

// 0.001° of latitude is about 111 m.
List<TripPoint> _points(String tripId, List<double> lats) => [
  for (final (i, lat) in lats.indexed)
    TripPoint(
      id: i,
      tripId: tripId,
      timestamp: DateTime(2024).add(Duration(seconds: i)),
      latitude: lat,
      longitude: 20,
    ),
];

List<List<double>> _lats(
  List<Trip> trips,
  List<TripPoint> points, [
  List<PrivacyZone> zones = const [],
]) => [
  for (final line in drivenLines(trips, points, zones))
    [for (final p in line.points) p.latitude],
];

void main() {
  // A broken style only shows up as a black screen on a device.
  test('road map style is valid JSON with a tile source', () {
    final style = jsonDecode(monochromeRoadStyle) as Map<String, dynamic>;
    expect(
      style['sources']['openmaptiles']['url'],
      'https://tiles.openfreemap.org/planet',
    );
  });

  test('thins crowded points and splits at dropouts', () {
    expect(
      _lats([
        _trip('a'),
      ], _points('a', [10.0, 10.00001, 10.001, 10.1, 10.101, 10.2])),
      [
        [10.0, 10.001],
        [10.1, 10.101],
      ],
    );
  });

  test('leaves out unfinished trips', () {
    expect(
      _lats([_trip('open', finished: false)], _points('open', [10.0, 10.001])),
      isEmpty,
    );
  });

  test('keeps sparse imported points joined and marks them imported', () {
    // 0.05° is about 5.5 km, far past the GPS dropout limit.
    final lines = drivenLines(
      [_trip('google-1'), _trip('gps')],
      [
        ..._points('google-1', [10.0, 10.05, 10.1]),
        ..._points('gps', [10.0, 10.05]),
      ],
      [],
    );
    expect([for (final l in lines) (l.points.length, l.imported)], [(3, true)]);
  });

  test('never draws the part of a trip inside a privacy zone', () {
    final home = PrivacyZone(
      id: 'home',
      name: 'Home',
      latitude: 10,
      longitude: 20,
      radiusM: 50,
      createdAt: DateTime(2024),
    );
    expect(_lats([_trip('a')], _points('a', [10.0, 10.001, 10.002]), [home]), [
      [10.001, 10.002],
    ]);
  });

  test('filters pick recorded, imported or both', () {
    final lines = drivenLines(
      [_trip('google-1'), _trip('gps')],
      [
        ..._points('google-1', [10.0, 10.05]),
        ..._points('gps', [10.0, 10.001]),
      ],
      [],
    );
    int count(RoadFilter f) => lines.where(f.includes).length;
    expect(
      (count(RoadFilter.all), count(RoadFilter.recorded), count(RoadFilter.imported)),
      (2, 1, 1),
    );
  });
}
