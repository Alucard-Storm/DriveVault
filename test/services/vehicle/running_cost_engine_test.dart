import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/vehicle/running_cost_engine.dart';
import 'package:flutter_test/flutter_test.dart';

FuelLog _fill(int day, double odometerKm, double? cost) => FuelLog(
      id: 'f$day',
      vehicleId: 'v',
      filledAt: DateTime(2026, 1, day),
      volumeL: 30,
      costTotal: cost,
      odometerM: odometerKm * 1000,
      isFullTank: true,
      createdAt: DateTime(2026, 1, day),
    );

MaintenanceRecord _service(DateTime at, double? cost) => MaintenanceRecord(
      id: 's$at',
      vehicleId: 'v',
      description: 'Oil',
      performedAt: at,
      cost: cost,
      createdAt: at,
    );

void main() {
  test('needs two fill-ups to say anything', () {
    expect(runningCost([], []), isNull);
    expect(runningCost([_fill(1, 100, 3000)], []), isNull);
  });

  test('fuel cost per km counts each fill against the distance since the last',
      () {
    // The first fill-up only marks the start; 500 km for 3000, 500 for 2000.
    final cost = runningCost(
      [_fill(1, 1000, 9999), _fill(10, 1500, 3000), _fill(20, 2000, 2000)],
      [],
    )!;
    expect(cost.fuelPerKm, 5.0);
    expect(cost.servicePerKm, 0);
    expect(cost.perKm, 5.0);
    expect(cost.spanDistanceM, 1000000);
  });

  test('a fill-up with no price is left out, not counted as free', () {
    final cost = runningCost(
      [_fill(1, 1000, null), _fill(10, 1500, null), _fill(20, 2000, 2500)],
      [],
    )!;
    expect(cost.fuelPerKm, 5.0); // 2500 over the 500 km that had a price
  });

  test('no prices at all gives no per-km figure', () {
    final cost =
        runningCost([_fill(1, 0, null), _fill(2, 100, null)], [])!;
    expect(cost.fuelPerKm, isNull);
    expect(cost.perKm, isNull);
  });

  test('service costs inside the span are added; outside it are not', () {
    final cost = runningCost(
      [_fill(1, 0, null), _fill(20, 1000, 5000)],
      [
        _service(DateTime(2026, 1, 10), 1000), // inside
        _service(DateTime(2025, 12, 1), 99999), // before
        _service(DateTime(2026, 1, 12), null), // no cost
      ],
    )!;
    expect(cost.servicePerKm, 1.0);
    expect(cost.perKm, 6.0);
  });

  test('an odometer that goes backwards is ignored', () {
    final cost = runningCost(
      [_fill(1, 1000, null), _fill(5, 900, 4000), _fill(9, 1100, 1000)],
      [],
    )!;
    expect(cost.spanDistanceM, 200000);
  });
}
