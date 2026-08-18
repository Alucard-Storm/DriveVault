/// A single GPS fix, decoupled from any specific location plugin so it's
/// trivial to construct synthetically in tests.
class LocationSample {
  const LocationSample({
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    this.speedMps,
    this.altitudeM,
    this.accuracyM,
  });

  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final double? speedMps;
  final double? altitudeM;
  final double? accuracyM;
}
