import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/vehicle/service_reminder_engine.dart';
import 'package:flutter_test/flutter_test.dart';

ServiceReminder _reminder({
  double? intervalKm,
  int? intervalDays,
  DateTime? lastPerformedAt,
  double? lastPerformedOdometerM,
}) {
  return ServiceReminder(
    id: 'reminder-1',
    vehicleId: 'vehicle-1',
    description: 'Oil change',
    intervalKm: intervalKm,
    intervalDays: intervalDays,
    lastPerformedAt: lastPerformedAt,
    lastPerformedOdometerM: lastPerformedOdometerM,
    createdAt: DateTime(2026, 1, 1),
  );
}

MaintenanceRecord _record({
  required DateTime performedAt,
  double? odometerM,
}) {
  return MaintenanceRecord(
    id: 'record-${performedAt.millisecondsSinceEpoch}',
    vehicleId: 'vehicle-1',
    description: 'Oil change',
    performedAt: performedAt,
    odometerM: odometerM,
    reminderId: 'reminder-1',
    createdAt: performedAt,
  );
}

void main() {
  final now = DateTime(2026, 6, 1);

  group('statusFor', () {
    // intervalKm is stored in km; odometer fields are in meters — the
    // engine converts (intervalKm * 1000) internally. All expected values
    // below are hand-computed with that conversion in mind.
    test('not due: plenty of distance and time remaining', () {
      final reminder = _reminder(
        intervalKm: 10, // due at +10km = +10000m
        intervalDays: 180,
        lastPerformedAt: DateTime(2026, 5, 1),
        lastPerformedOdometerM: 100000, // 100km
      );

      final status = statusFor(reminder,
          currentOdometerM: 101000, now: now); // driven 1km since

      expect(status.kmRemaining, 9);
      expect(status.daysRemaining, greaterThan(0));
      expect(status.isOverdue, isFalse);
    });

    test('due soon but not overdue: small positive remaining', () {
      final reminder = _reminder(
        intervalKm: 10,
        lastPerformedAt: DateTime(2026, 5, 1),
        lastPerformedOdometerM: 100000,
      );

      final status = statusFor(reminder,
          currentOdometerM: 109500, now: now); // driven 9.5km of 10km

      expect(status.kmRemaining, 0.5);
      expect(status.isOverdue, isFalse);
    });

    test('overdue by distance only', () {
      final reminder = _reminder(
        intervalKm: 10,
        lastPerformedAt: DateTime(2026, 5, 1),
        lastPerformedOdometerM: 100000,
      );

      final status = statusFor(reminder,
          currentOdometerM: 111000, now: now); // driven 11km of 10km

      expect(status.kmRemaining, -1);
      expect(status.isOverdue, isTrue);
    });

    test('overdue by time only', () {
      final reminder = _reminder(
        intervalDays: 30,
        lastPerformedAt: DateTime(2026, 1, 1),
      );

      final status = statusFor(reminder,
          currentOdometerM: 100000, now: now);

      expect(status.daysRemaining, lessThan(0));
      expect(status.isOverdue, isTrue);
    });

    test('overdue by both distance and time is still just isOverdue: true',
        () {
      final reminder = _reminder(
        intervalKm: 5,
        intervalDays: 30,
        lastPerformedAt: DateTime(2026, 1, 1),
        lastPerformedOdometerM: 100000,
      );

      final status = statusFor(reminder,
          currentOdometerM: 200000, now: now); // driven 100km of 5km

      expect(status.kmRemaining, lessThan(0));
      expect(status.daysRemaining, lessThan(0));
      expect(status.isOverdue, isTrue);
    });

    test('a reminder with no baseline at all is not overdue', () {
      final reminder = _reminder(intervalKm: 10000, intervalDays: 180);

      final status = statusFor(reminder,
          currentOdometerM: 999999999, now: now);

      expect(status.kmRemaining, isNull);
      expect(status.daysRemaining, isNull);
      expect(status.isOverdue, isFalse);
    });

    test(
        "last performed is sourced from a linked maintenance record over "
        "the reminder's own seed fields when both exist", () {
      final reminder = _reminder(
        intervalKm: 10,
        // Seed fields say "long ago, odometer 0" — should be overridden.
        lastPerformedAt: DateTime(2020, 1, 1),
        lastPerformedOdometerM: 0,
      );
      final linkedRecords = [
        _record(performedAt: DateTime(2026, 5, 1), odometerM: 100000),
      ];

      final status = statusFor(
        reminder,
        currentOdometerM: 105000,
        now: now,
        linkedRecords: linkedRecords,
      );

      // If the stale seed field (odometer 0) were used, kmRemaining would
      // be hugely negative instead of 5.
      expect(status.kmRemaining, 5);
      expect(status.isOverdue, isFalse);
    });

    test('the most recent of multiple linked records is used', () {
      final reminder = _reminder(intervalKm: 10);
      final linkedRecords = [
        _record(performedAt: DateTime(2026, 1, 1), odometerM: 50000),
        _record(performedAt: DateTime(2026, 5, 1), odometerM: 100000),
      ];

      final status = statusFor(
        reminder,
        currentOdometerM: 105000,
        now: now,
        linkedRecords: linkedRecords,
      );

      expect(status.kmRemaining, 5);
    });
  });
}
