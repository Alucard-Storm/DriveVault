import '../database/app_database.dart';

/// The vehicle's current odometer: the latest manual reading, plus the
/// distance of every completed trip recorded *after* that reading. Trips
/// before the reading must not be double-counted — the reading is a fresh
/// anchor, not an adjustment to a running GPS-only total.
///
/// Manual readings (not a pure GPS-summed total) are deliberately in scope:
/// service reminders depend on odometer accuracy, and a pure-GPS figure
/// silently under-counts any driving that happened while the app wasn't
/// recording.
double currentOdometerM(OdometerReading latestReading, List<Trip> allTrips) {
  final distanceSinceReading = allTrips
      .where((t) => t.endedAt != null)
      .where((t) => t.startedAt.isAfter(latestReading.recordedAt))
      .fold(0.0, (sum, t) => sum + t.distanceM);

  return latestReading.odometerM + distanceSinceReading;
}
