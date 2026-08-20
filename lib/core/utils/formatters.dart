const double _metersPerKm = 1000.0;
const double _mpsToKmh = 3.6;

String formatDistanceKm(double meters) {
  final km = meters / _metersPerKm;
  return '${km.toStringAsFixed(1)} km';
}

String formatSpeedKmh(double metersPerSecond) {
  final kmh = metersPerSecond * _mpsToKmh;
  return '${kmh.round()} km/h';
}

String formatFuelEconomyKmPerL(double? kmPerL) {
  if (kmPerL == null) return '—';
  return '${kmPerL.toStringAsFixed(1)} km/L';
}

String formatDuration(int seconds) {
  final d = Duration(seconds: seconds);
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  return '${m}m';
}

String formatDurationClock(int seconds) {
  final d = Duration(seconds: seconds);
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:$mm:$ss';
  return '$mm:$ss';
}
