import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../database/app_database.dart';
import 'trip_csv_exporter.dart';
import 'trip_gpx_exporter.dart';
import 'trip_json_exporter.dart';

enum ExportFormat {
  gpx('gpx'),
  json('json'),
  csv('csv');

  const ExportFormat(this.extension);

  final String extension;
}

/// Writes the trip to a temp file and hands it to the OS share sheet.
/// [redactedPoints] must already have any privacy-zone redaction applied —
/// this is the only place that touches the filesystem/platform channel, so
/// it can't be unit-tested here (same category as GeolocatorGpsService);
/// the serializers it calls are pure and fully tested separately.
Future<void> exportAndShare(
  Trip trip,
  List<TripPoint> redactedPoints,
  ExportFormat format,
) async {
  final content = switch (format) {
    ExportFormat.gpx => toGpx(trip, redactedPoints),
    ExportFormat.json => toJson(trip, redactedPoints),
    ExportFormat.csv => toCsv(trip, redactedPoints),
  };

  // Temp dir, not the documents dir the encrypted DB lives in.
  final dir = await getTemporaryDirectory();
  final filename =
      'drivevault-trip-${DateFormat('yyyyMMdd-HHmm').format(trip.startedAt)}.${format.extension}';
  final file = File(p.join(dir.path, filename));
  await file.writeAsString(content);

  await SharePlus.instance.share(ShareParams(
    files: [XFile(file.path)],
    subject: 'DriveVault trip export',
  ));
}
