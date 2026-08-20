import '../database/app_database.dart';

/// GPX 1.1 (https://www.topografix.com/GPX/1/1/gpx.xsd) track export.
/// Hand-built via StringBuffer rather than an XML-builder dependency — the
/// schema is simple enough that string templating is clearer.
///
/// [redactedPoints] must already have any privacy-zone redaction applied —
/// this function does not know about zones and will export exactly what
/// it's given, including trip.startLat/startLng/endLat/endLng which are
/// deliberately never read here (they're separate from the point list and
/// aren't covered by point-level redaction).
String toGpx(Trip trip, List<TripPoint> redactedPoints) {
  final buffer = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<gpx version="1.1" creator="DriveVault" '
      'xmlns="http://www.topografix.com/GPX/1/1" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
      'xsi:schemaLocation="http://www.topografix.com/GPX/1/1 '
      'http://www.topografix.com/GPX/1/1/gpx.xsd">',
    )
    ..writeln('  <trk>')
    ..writeln('    <name>${_xmlEscape(_tripName(trip))}</name>')
    ..writeln('    <trkseg>');

  for (final point in redactedPoints) {
    buffer.writeln(
      '      <trkpt lat="${point.latitude}" lon="${point.longitude}">',
    );
    if (point.altitudeM != null) {
      buffer.writeln('        <ele>${point.altitudeM}</ele>');
    }
    buffer.writeln(
      '        <time>${point.timestamp.toUtc().toIso8601String()}</time>',
    );
    buffer.writeln('      </trkpt>');
  }

  buffer
    ..writeln('    </trkseg>')
    ..writeln('  </trk>')
    ..writeln('</gpx>');

  return buffer.toString();
}

String _tripName(Trip trip) => 'DriveVault trip ${trip.startedAt.toUtc().toIso8601String()}';

String _xmlEscape(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');
