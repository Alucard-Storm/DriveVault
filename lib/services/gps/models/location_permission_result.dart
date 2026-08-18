/// Outcome of requesting location permission, collapsed from whatever the
/// underlying plugin returns into the three states the app cares about.
enum LocationPermissionResult {
  /// Foreground-only permission granted. Trip recording will stop once the
  /// app is backgrounded/screen locked.
  whileInUse,

  /// Full "always" permission granted — background tracking will work.
  always,

  /// Denied, or location services are off — trip recording cannot start.
  denied,
}
