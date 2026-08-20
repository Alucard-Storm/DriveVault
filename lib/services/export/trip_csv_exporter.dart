import '../database/app_database.dart';

const _csvHeader = 'timestamp,latitude,longitude,speed_mps,altitude_m,accuracy_m';

/// A clean, re-importable point table — no trip-level summary row mixed in.
/// [redactedPoints] must already have any privacy-zone redaction applied.
String toCsv(Trip trip, List<TripPoint> redactedPoints) {
  final buffer = StringBuffer()..writeln(_csvHeader);
  for (final p in redactedPoints) {
    buffer.writeln([
      p.timestamp.toUtc().toIso8601String(),
      p.latitude,
      p.longitude,
      p.speedMps ?? '',
      p.altitudeM ?? '',
      p.accuracyM ?? '',
    ].join(','));
  }
  return buffer.toString();
}
