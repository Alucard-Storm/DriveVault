import 'dart:convert';

import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/import/google_timeline_importer.dart';
import 'package:drivevault/services/import/google_timeline_parser.dart';
import 'package:flutter_test/flutter_test.dart';

// Synthetic coordinates only — never commit a real Timeline export.
final _android = jsonEncode({
  'semanticSegments': [
    {
      'startTime': '2024-03-01T09:00:00.000+05:30',
      'endTime': '2024-03-01T09:30:00.000+05:30',
      'activity': {
        'start': {'latLng': '10.0°, 20.0°'},
        'end': {'latLng': '10.1°, 20.0°'},
        'distanceMeters': 12000.0,
        'topCandidate': {'type': 'IN_PASSENGER_VEHICLE'},
      },
    },
    {
      'startTime': '2024-03-01T08:00:00.000+05:30',
      'endTime': '2024-03-01T10:00:00.000+05:30',
      'timelinePath': [
        {'point': '10.05°, 20.0°', 'time': '2024-03-01T09:15:00.000+05:30'},
        {'point': '11.0°, 20.0°', 'time': '2024-03-01T09:45:00.000+05:30'},
      ],
    },
    {
      'startTime': '2024-03-01T11:00:00.000+05:30',
      'endTime': '2024-03-01T11:30:00.000+05:30',
      'activity': {
        'topCandidate': {'type': 'WALKING'},
      },
    },
  ],
});

final _ios = jsonEncode([
  {
    'startTime': '2024-03-02T09:00:00.000+05:30',
    'endTime': '2024-03-02T09:20:00.000+05:30',
    'activity': {
      'start': 'geo:10.0,20.0',
      'end': 'geo:10.1,20.0',
      'topCandidate': {'type': 'in passenger vehicle'},
    },
  },
  {
    'startTime': '2024-03-02T09:00:00.000+05:30',
    'endTime': '2024-03-02T11:00:00.000+05:30',
    'timelinePath': [
      {'point': 'geo:10.05,20.0', 'durationMinutesOffsetFromStartTime': '10'},
    ],
  },
]);

void main() {
  test('Android export: vehicle drives only, path sliced to the drive', () {
    final drive = parseGoogleTimeline(_android).single;
    expect(drive.distanceM, 12000);
    expect(drive.points.map((p) => p.lat), [10.0, 10.05, 10.1]);
  });

  test('iOS export: geo: strings and offset-timed path points', () {
    final drive = parseGoogleTimeline(_ios).single;
    expect(drive.distanceM, isNull);
    expect(drive.points.map((p) => p.lat), [10.0, 10.05, 10.1]);
  });

  test('rejects files that are not a Timeline export', () {
    expect(() => parseGoogleTimeline('{"a": 1}'), throwsFormatException);
    expect(() => parseGoogleTimeline('not json'), throwsFormatException);
  });

  test('imports once, and never over an existing trip', () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    final vehicleId = (await db.vehicleDao.watchAllVehicles().first).first.id;
    await db.tripDao.startTrip(
      id: 'gps',
      vehicleId: vehicleId,
      startedAt: DateTime.parse('2024-03-02T09:05:00.000+05:30'),
    );
    await db.tripDao.finalizeTrip(
      id: 'gps',
      endedAt: DateTime.parse('2024-03-02T09:15:00.000+05:30'),
      distanceM: 1,
      durationS: 600,
      movingDurationS: 600,
      stoppedDurationS: 0,
      averageSpeedMps: 1,
      maximumSpeedMps: 1,
    );
    final drives = [
      ...parseGoogleTimeline(_android),
      ...parseGoogleTimeline(_ios),
    ];

    expect(await importTimelineDrives(db, drives, vehicleId: vehicleId), 1);
    expect(await importTimelineDrives(db, drives, vehicleId: vehicleId), 0);

    final trip = (await db.tripDao.getAllTrips()).singleWhere(isImportedTrip);
    expect(trip.durationS, 1800);
    expect(trip.endedAt, isNotNull);
    expect(await db.tripDao.getTripPoints(trip.id), hasLength(3));
  });

  test('parses coordinates even when the degree sign is mis-decoded', () {
    final text = _android.replaceAll('°', 'Â°');
    expect(parseGoogleTimeline(text).single.points.map((p) => p.lat),
        [10.0, 10.05, 10.1]);
  });

  test('re-importing replaces an earlier import that saved no points',
      () async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    final vehicleId = (await db.vehicleDao.watchAllVehicles().first).first.id;
    final drive = parseGoogleTimeline(_android).single;
    final bare = TimelineDrive(
      startedAt: drive.startedAt,
      endedAt: drive.endedAt,
      distanceM: drive.distanceM,
      points: const [],
    );

    expect(await importTimelineDrives(db, [bare], vehicleId: vehicleId), 1);
    expect(await importTimelineDrives(db, [drive], vehicleId: vehicleId), 1);

    final trips = await db.tripDao.getAllTrips();
    expect(trips, hasLength(1));
    expect(await db.tripDao.getTripPoints(trips.single.id), hasLength(3));
  });
}
