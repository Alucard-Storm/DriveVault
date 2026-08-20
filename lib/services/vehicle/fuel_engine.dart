import '../database/app_database.dart';

/// Fuel economy between two consecutive full-tank fill-ups.
class FuelInterval {
  const FuelInterval({
    required this.startFilledAt,
    required this.endFilledAt,
    required this.distanceM,
    required this.fuelL,
  });

  final DateTime startFilledAt;
  final DateTime endFilledAt;
  final double distanceM;
  final double fuelL;

  double get kmPerL => (distanceM / 1000) / fuelL;
}

/// One entry per consecutive pair of full-tank logs (A -> B). [logs] must
/// already be sorted ascending by filledAt (the caller's responsibility,
/// matching TripDao.getAllTrips's convention).
///
/// A's own volume is excluded from the interval's fuel figure — it was
/// already in the tank at the start of the interval, not consumed during
/// it. Any partial fill-ups strictly between A and B add to the fuel
/// consumed without producing their own interval, since economy is only
/// well-defined between two known-full points.
List<FuelInterval> intervalEconomies(List<FuelLog> logs) {
  final fullTankIndices = [
    for (var i = 0; i < logs.length; i++)
      if (logs[i].isFullTank) i,
  ];

  final intervals = <FuelInterval>[];
  for (var k = 0; k < fullTankIndices.length - 1; k++) {
    final a = logs[fullTankIndices[k]];
    final b = logs[fullTankIndices[k + 1]];

    final distanceM = b.odometerM - a.odometerM;
    var fuelL = b.volumeL;
    for (var i = fullTankIndices[k] + 1; i < fullTankIndices[k + 1]; i++) {
      fuelL += logs[i].volumeL;
    }

    // Guards against bad data entry (odometer typo, zero-volume log) rather
    // than producing negative economy or dividing by zero.
    if (distanceM <= 0 || fuelL <= 0) continue;

    intervals.add(FuelInterval(
      startFilledAt: a.filledAt,
      endFilledAt: b.filledAt,
      distanceM: distanceM,
      fuelL: fuelL,
    ));
  }
  return intervals;
}

/// Total distance / total fuel across all valid intervals — not the mean of
/// per-interval economies, which is wrong when intervals cover unequal
/// distances (a short high-consumption interval would be weighted the same
/// as a long efficient one). Null if there are no valid intervals.
double? lifetimeAverageKmPerL(List<FuelLog> logs) {
  final intervals = intervalEconomies(logs);
  if (intervals.isEmpty) return null;

  final totalDistanceM = intervals.fold(0.0, (sum, i) => sum + i.distanceM);
  final totalFuelL = intervals.fold(0.0, (sum, i) => sum + i.fuelL);
  if (totalFuelL <= 0) return null;

  return (totalDistanceM / 1000) / totalFuelL;
}

double totalFuelCost(List<FuelLog> logs) =>
    logs.fold(0.0, (sum, l) => sum + (l.costTotal ?? 0));
