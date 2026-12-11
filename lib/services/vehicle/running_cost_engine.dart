import '../database/app_database.dart';

/// What driving costs per kilometre, from the fuel log and service records.
class RunningCost {
  const RunningCost({
    required this.fuelPerKm,
    required this.servicePerKm,
    required this.spanDistanceM,
    required this.from,
    required this.to,
  });

  /// Null when no fill-up in the span has a cost.
  final double? fuelPerKm;
  final double servicePerKm;

  /// Distance between the first and last fuel log, per the odometer.
  final double spanDistanceM;
  final DateTime from;
  final DateTime to;

  double? get perKm => fuelPerKm == null ? null : fuelPerKm! + servicePerKm;
}

/// Running cost over the stretch the fuel log covers, or null if it doesn't
/// cover one yet (needs two logs with a rising odometer).
///
/// Distance comes from the logged odometer, not from trips: trips include
/// imported drives and rides as a passenger, which would make driving look
/// cheaper than it was. Each fill-up's cost is counted against the distance
/// since the previous fill-up; fill-ups without a cost are left out of both
/// sides, so a missing price doesn't read as free fuel. Service costs count
/// when performed inside the span. [logsAscending] must be sorted by filledAt.
RunningCost? runningCost(
  List<FuelLog> logsAscending,
  List<MaintenanceRecord> records,
) {
  var spanM = 0.0;
  var pricedM = 0.0;
  var fuelCost = 0.0;
  for (var i = 1; i < logsAscending.length; i++) {
    final m = logsAscending[i].odometerM - logsAscending[i - 1].odometerM;
    if (m <= 0) continue; // odometer typo
    spanM += m;
    final cost = logsAscending[i].costTotal;
    if (cost != null) {
      pricedM += m;
      fuelCost += cost;
    }
  }
  if (spanM <= 0) return null;

  final from = logsAscending.first.filledAt;
  final to = logsAscending.last.filledAt;
  final serviceCost = records
      .where((r) =>
          r.cost != null &&
          !r.performedAt.isBefore(from) &&
          !r.performedAt.isAfter(to))
      .fold(0.0, (sum, r) => sum + r.cost!);

  return RunningCost(
    fuelPerKm: pricedM > 0 ? fuelCost / (pricedM / 1000) : null,
    servicePerKm: serviceCost / (spanM / 1000),
    spanDistanceM: spanM,
    from: from,
    to: to,
  );
}
