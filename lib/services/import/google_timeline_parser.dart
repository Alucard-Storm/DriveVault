import 'dart:convert';
import 'dart:isolate';

/// One vehicle drive read out of a Google Maps Timeline export.
class TimelineDrive {
  const TimelineDrive({
    required this.startedAt,
    required this.endedAt,
    required this.distanceM,
    required this.points,
  });

  final DateTime startedAt;
  final DateTime endedAt;

  /// Google's own figure, null when the export doesn't carry one.
  final double? distanceM;
  final List<TimelinePoint> points;
}

typedef TimelinePoint = ({DateTime time, double lat, double lng});

/// Walking, transit, flights etc. don't belong in a driving archive.
const _vehicleTypes = {'IN_PASSENGER_VEHICLE', 'IN_VEHICLE', 'MOTORCYCLING'};

/// Parses the on-device Timeline export: Android's `{"semanticSegments": []}`
/// or iOS's top-level array. Drives come back oldest first; entries that are
/// incomplete are skipped.
///
/// shortcut: the old Takeout `timelineObjects` files aren't read; add them if
/// someone still has one to import.
List<TimelineDrive> parseGoogleTimeline(String content) {
  final root = jsonDecode(content);
  final segments = root is List
      ? root
      : root is Map
      ? root['semanticSegments']
      : null;
  if (segments is! List) {
    throw const FormatException('Not a Google Maps Timeline export');
  }

  // Route points live in their own segments, bucketed by time rather than by
  // drive, so collect them all first and slice per drive afterwards.
  final path = <TimelinePoint>[];
  for (final segment in segments.whereType<Map>()) {
    final entries = segment['timelinePath'];
    if (entries is! List) continue;
    final segmentStart = _time(segment['startTime']);
    for (final entry in entries.whereType<Map>()) {
      final latLng = _latLng(entry['point']);
      var time = _time(entry['time']);
      final offset = _number(entry['durationMinutesOffsetFromStartTime']);
      if (time == null && segmentStart != null && offset != null) {
        time = segmentStart.add(Duration(minutes: offset.round()));
      }
      if (latLng == null || time == null) continue;
      path.add((time: time, lat: latLng.$1, lng: latLng.$2));
    }
  }
  path.sort((a, b) => a.time.compareTo(b.time));

  final activities = <(DateTime, DateTime, Map)>[];
  for (final segment in segments.whereType<Map>()) {
    final activity = segment['activity'];
    if (activity is! Map) continue;
    final candidate = activity['topCandidate'];
    final type = candidate is Map ? candidate['type'] : null;
    if (type is! String ||
        !_vehicleTypes.contains(type.toUpperCase().replaceAll(' ', '_'))) {
      continue;
    }
    final start = _time(segment['startTime']);
    final end = _time(segment['endTime']);
    if (start == null || end == null || !end.isAfter(start)) continue;
    activities.add((start, end, activity));
  }
  activities.sort((a, b) => a.$1.compareTo(b.$1));

  final drives = <TimelineDrive>[];
  var first = 0;
  for (final (start, end, activity) in activities) {
    while (first < path.length && path[first].time.isBefore(start)) {
      first++;
    }
    final from = _latLng(activity['start']);
    final to = _latLng(activity['end']);
    final points = <TimelinePoint>[
      if (from != null) (time: start, lat: from.$1, lng: from.$2),
      for (var i = first; i < path.length && !path[i].time.isAfter(end); i++)
        path[i],
      if (to != null) (time: end, lat: to.$1, lng: to.$2),
    ];
    drives.add(
      TimelineDrive(
        startedAt: start,
        endedAt: end,
        distanceM: _number(activity['distanceMeters']),
        points: points,
      ),
    );
  }
  return drives;
}

/// Years of history can be tens of MB, so parse off the UI thread. Top-level so
/// the closure captures only [content]; one created inside a widget method
/// drags unsendable UI state into the isolate and fails.
Future<List<TimelineDrive>> parseGoogleTimelineInBackground(String content) =>
    Isolate.run(() => parseGoogleTimeline(content));

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

/// iOS writes numbers as strings, Android as numbers.
double? _number(Object? value) => value is num
    ? value.toDouble()
    : value is String
    ? double.tryParse(value)
    : null;

/// Accepts `"12.97°, 77.59°"` (Android), `"geo:12.97,77.59"` (iOS), and the
/// `{"latLng": ...}` wrapper Android puts around activity endpoints.
(double, double)? _latLng(Object? value) {
  if (value is Map) value = value['latLng'];
  if (value is! String) return null;
  // Pull out the two numbers and ignore whatever surrounds them, so a
  // mis-decoded degree sign can't break the parse.
  final numbers = RegExp(r'-?\d+(\.\d+)?').allMatches(value).toList();
  if (numbers.length < 2) return null;
  final lat = double.parse(numbers[0].group(0)!);
  final lng = double.parse(numbers[1].group(0)!);
  if (lat.abs() > 90 || lng.abs() > 180) return null;
  return (lat, lng);
}
