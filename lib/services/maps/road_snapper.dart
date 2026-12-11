import 'dart:collection';
import 'dart:isolate';
import 'dart:math' as math;

import '../../core/utils/geo_utils.dart';

/// A coordinate as (latitude, longitude). Plain records so whole road networks
/// can be handed to a background isolate.
typedef Pt = (double, double);

const _nodeSpacingM = 10.0; // roads are cut into pieces this long
const _maxSnapM = 40.0; // a point farther than this from any road is dropped
const _cellDeg = 0.0005; // grid cell, ~55 m
const _mPerDegLat = 111320.0;

/// A map view as (south, west, north, east).
typedef Bounds = (double, double, double, double);

/// Snaps GPS tracks onto a road network, entirely on the device.
///
/// Each point goes to its nearest road node. Consecutive points are joined by
/// the shortest path along the roads, so sparse tracks (a point every few
/// minutes) follow the real road instead of cutting corners. Where no road
/// path is found, the line is broken instead of guessed.
///
/// shortcut: every point snaps to its own nearest node with no look-ahead, so
/// a point beside a parallel road can pick the wrong one; add a proper
/// hidden-Markov matcher if that shows up.
class RoadSnapper {
  RoadSnapper(List<List<Pt>> roads) {
    for (final road in roads) {
      var previous = -1;
      for (var i = 0; i < road.length; i++) {
        if (i > 0) {
          final a = road[i - 1];
          final b = road[i];
          final pieces = math.max(1, (_distance(a, b) / _nodeSpacingM).ceil());
          for (var k = 1; k <= pieces; k++) {
            final f = k / pieces;
            final p = (a.$1 + (b.$1 - a.$1) * f, a.$2 + (b.$2 - a.$2) * f);
            final node = _node(p);
            if (previous >= 0 && node != previous) _link(previous, node);
            previous = node;
          }
        } else {
          previous = _node(road[0]);
        }
      }
    }
  }

  final _ids = <int, int>{};
  final _pts = <Pt>[];
  final _edges = <List<int>>[];
  final _grid = <int, List<int>>{};

  static int _key(double lat, double lng) =>
      (lat * 1e6).round() * 400000000 + (lng * 1e6).round();

  static int _cell(double lat, double lng) =>
      (lat / _cellDeg).floor() * 2000003 + (lng / _cellDeg).floor();

  int _node(Pt p) => _ids.putIfAbsent(_key(p.$1, p.$2), () {
        _pts.add(p);
        _edges.add([]);
        _grid.putIfAbsent(_cell(p.$1, p.$2), () => []).add(_pts.length - 1);
        return _pts.length - 1;
      });

  void _link(int a, int b) {
    _edges[a].add(b);
    _edges[b].add(a);
  }

  static double _distance(Pt a, Pt b) => haversineDistanceMeters(
      lat1: a.$1, lng1: a.$2, lat2: b.$1, lng2: b.$2);

  int _nearest(Pt p) {
    final dLat = _maxSnapM / _mPerDegLat;
    final dLng = _maxSnapM / (_mPerDegLat * math.cos(p.$1 * math.pi / 180));
    var best = -1;
    var bestM = _maxSnapM;
    for (var r = ((p.$1 - dLat) / _cellDeg).floor();
        r <= ((p.$1 + dLat) / _cellDeg).floor();
        r++) {
      for (var c = ((p.$2 - dLng) / _cellDeg).floor();
          c <= ((p.$2 + dLng) / _cellDeg).floor();
          c++) {
        for (final n in _grid[r * 2000003 + c] ?? const <int>[]) {
          final m = _distance(p, _pts[n]);
          if (m <= bestM) {
            bestM = m;
            best = n;
          }
        }
      }
    }
    return best;
  }

  /// Shortest road path from [from] to [to] (A*), or null if it costs more
  /// than [maxM] or doesn't exist.
  List<int>? _route(int from, int to, double maxM) {
    final g = <int, double>{from: 0};
    final parent = <int, int>{};
    final f = <int, double>{from: _distance(_pts[from], _pts[to])};
    final open = SplayTreeSet<int>((a, b) {
      final c = f[a]!.compareTo(f[b]!);
      return c != 0 ? c : a.compareTo(b);
    })
      ..add(from);
    final done = <int>{};
    while (open.isNotEmpty) {
      final n = open.first;
      open.remove(n);
      if (n == to) {
        final path = [n];
        while (parent.containsKey(path.last)) {
          path.add(parent[path.last]!);
        }
        return path.reversed.toList();
      }
      if (f[n]! > maxM) return null;
      done.add(n);
      for (final m in _edges[n]) {
        if (done.contains(m)) continue;
        final cost = g[n]! + _distance(_pts[n], _pts[m]);
        if (cost >= (g[m] ?? double.infinity)) continue;
        // An already-queued node must leave before its priority changes.
        if (f.containsKey(m)) open.remove(m);
        g[m] = cost;
        parent[m] = n;
        f[m] = cost + _distance(_pts[m], _pts[to]);
        open.add(m);
      }
    }
    return null;
  }

  /// How much of the road network inside [view] the [driven] lines cover:
  /// metres of distinct road pieces, so driving a road twice counts once.
  /// Lines must be ones this snapper produced (their points are its nodes);
  /// pieces it doesn't know are skipped.
  ///
  /// shortcut: a piece counts as inside when its first node is, so the figure
  /// is off by a piece at the edge of the view.
  ({double roadM, double drivenM}) coverage(List<List<Pt>> driven, Bounds view) {
    bool inside(int n) =>
        _pts[n].$1 >= view.$1 &&
        _pts[n].$1 <= view.$3 &&
        _pts[n].$2 >= view.$2 &&
        _pts[n].$2 <= view.$4;
    int edge(int a, int b) => a < b ? a * 0x100000000 + b : b * 0x100000000 + a;

    var roadM = 0.0;
    for (var a = 0; a < _pts.length; a++) {
      if (!inside(a)) continue;
      for (final b in _edges[a]) {
        if (a < b) roadM += _distance(_pts[a], _pts[b]);
      }
    }

    final seen = <int>{};
    var drivenM = 0.0;
    for (final line in driven) {
      for (var i = 1; i < line.length; i++) {
        final a = _ids[_key(line[i - 1].$1, line[i - 1].$2)];
        final b = _ids[_key(line[i].$1, line[i].$2)];
        if (a == null || b == null || a == b) continue;
        if (!_edges[a].contains(b) || !inside(a)) continue;
        if (seen.add(edge(a, b))) drivenM += _distance(_pts[a], _pts[b]);
      }
    }
    return (roadM: roadM, drivenM: drivenM);
  }

  /// The track laid onto the roads, as one or more lines. Empty if none of it
  /// is near a road.
  List<List<Pt>> snap(List<Pt> track) {
    final lines = <List<Pt>>[];
    var line = <Pt>[];
    void finish() {
      if (line.length > 1) lines.add(line);
      line = [];
    }

    var previous = -1;
    for (final p in track) {
      final node = _nearest(p);
      if (node < 0) {
        finish();
        previous = -1;
        continue;
      }
      if (previous < 0) {
        line.add(_pts[node]);
      } else if (node != previous) {
        final straight = _distance(_pts[previous], _pts[node]);
        final path = _route(previous, node, straight * 3 + 200);
        if (path == null) {
          finish();
          line.add(_pts[node]);
        } else {
          line.addAll(path.skip(1).map((n) => _pts[n]));
        }
      }
      previous = node;
    }
    finish();
    return lines;
  }
}

/// Road shapes out of vector-tile features decoded from GeoJSON.
List<List<Pt>> roadLinesFromFeatures(List features) {
  Pt pt(Object? c) {
    final lngLat = c as List; // GeoJSON order is [lng, lat]
    return ((lngLat[1] as num).toDouble(), (lngLat[0] as num).toDouble());
  }

  final roads = <List<Pt>>[];
  for (final f in features) {
    final g = (f as Map)['geometry'];
    if (g is! Map) continue;
    final coords = g['coordinates'];
    if (g['type'] == 'LineString') {
      roads.add([for (final c in coords as List) pt(c)]);
    } else if (g['type'] == 'MultiLineString') {
      for (final part in coords as List) {
        roads.add([for (final c in part as List) pt(c)]);
      }
    }
  }
  return roads;
}

/// Snapped tracks plus how much of the roads in view [alreadyDriven] and the
/// new tracks cover together.
typedef SnapResult = ({
  List<List<List<Pt>>> lines,
  ({double roadM, double drivenM}) coverage,
});

SnapResult _snapFeatures(
  List features,
  List<List<Pt>> tracks,
  List<List<Pt>> alreadyDriven,
  Bounds view,
) {
  final snapper = RoadSnapper(roadLinesFromFeatures(features));
  final lines = [for (final track in tracks) snapper.snap(track)];
  return (
    lines: lines,
    coverage: snapper.coverage([
      ...alreadyDriven,
      for (final l in lines) ...l,
    ], view),
  );
}

/// Reads the road features and snaps every track on a background isolate, so
/// none of it touches the UI thread. Top-level on purpose: a closure made
/// inside a widget would drag the widget into the isolate message.
Future<SnapResult> snapFeaturesInBackground(
  List features,
  List<List<Pt>> tracks, {
  List<List<Pt>> alreadyDriven = const [],
  Bounds view = (-90, -180, 90, 180),
}) =>
    Isolate.run(() => _snapFeatures(features, tracks, alreadyDriven, view));
