import '../database/app_database.dart';

class ReminderStatus {
  const ReminderStatus({
    this.kmRemaining,
    this.daysRemaining,
    required this.isOverdue,
  });

  /// Null if the reminder has no distance interval, or no resolvable
  /// "last performed" baseline yet.
  final double? kmRemaining;

  /// Null if the reminder has no time interval, or no resolvable
  /// "last performed" baseline yet.
  final int? daysRemaining;

  /// True if either remaining value is negative. The UI decides "due soon"
  /// display thresholds from the raw remaining values — this stays a thin,
  /// testable computation, not a display-policy decision.
  final bool isOverdue;
}

/// "Last performed" resolves in this order: the most recent
/// [linkedRecords] entry (by performedAt) -> the reminder's own seed
/// fields (lastPerformedAt/lastPerformedOdometerM, for maintenance done
/// before the app existed) -> unresolvable. A reminder with no baseline at
/// all is never considered overdue — it simply has nothing to measure from
/// yet.
ReminderStatus statusFor(
  ServiceReminder reminder, {
  required double currentOdometerM,
  required DateTime now,
  List<MaintenanceRecord> linkedRecords = const [],
}) {
  MaintenanceRecord? latestLinked;
  for (final record in linkedRecords) {
    if (latestLinked == null ||
        record.performedAt.isAfter(latestLinked.performedAt)) {
      latestLinked = record;
    }
  }

  final lastPerformedAt = latestLinked?.performedAt ?? reminder.lastPerformedAt;
  final lastPerformedOdometerM =
      latestLinked?.odometerM ?? reminder.lastPerformedOdometerM;

  double? kmRemaining;
  if (reminder.intervalKm != null && lastPerformedOdometerM != null) {
    final dueAtM = lastPerformedOdometerM + reminder.intervalKm! * 1000;
    kmRemaining = (dueAtM - currentOdometerM) / 1000;
  }

  int? daysRemaining;
  if (reminder.intervalDays != null && lastPerformedAt != null) {
    final dueAt = lastPerformedAt.add(Duration(days: reminder.intervalDays!));
    daysRemaining = dueAt.difference(now).inDays;
  }

  final isOverdue =
      (kmRemaining != null && kmRemaining < 0) ||
      (daysRemaining != null && daysRemaining < 0);

  return ReminderStatus(
    kmRemaining: kmRemaining,
    daysRemaining: daysRemaining,
    isOverdue: isOverdue,
  );
}
