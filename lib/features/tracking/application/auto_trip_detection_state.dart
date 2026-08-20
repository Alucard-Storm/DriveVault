enum AutoTripDetectionStatus { disabled, armed, cooldown, error }

class AutoTripDetectionState {
  const AutoTripDetectionState({
    this.status = AutoTripDetectionStatus.disabled,
    this.cooldownUntil,
    this.errorMessage,
  });

  final AutoTripDetectionStatus status;

  /// Set only while [status] is [AutoTripDetectionStatus.cooldown] — when
  /// the idle watcher is next allowed to re-arm.
  final DateTime? cooldownUntil;

  /// Set only while [status] is [AutoTripDetectionStatus.error].
  final String? errorMessage;

  // No copyWith: every transition in AutoTripDetectionController constructs
  // a fresh instance, since cooldownUntil/errorMessage are meaningful only
  // for one specific status each and must not leak from a prior state.
}
