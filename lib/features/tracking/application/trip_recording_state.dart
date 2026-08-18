import '../../../services/location/sampling_tier.dart';

enum TripRecordingStatus { idle, recording, stopping }

class TripRecordingState {
  const TripRecordingState({
    this.status = TripRecordingStatus.idle,
    this.tripId,
    this.elapsedS = 0,
    this.distanceM = 0,
    this.currentSpeedMps = 0,
    this.maxSpeedMps = 0,
    this.movingDurationS = 0,
    this.stoppedDurationS = 0,
    this.currentTier = SamplingTier.stationary,
    this.errorMessage,
  });

  final TripRecordingStatus status;
  final String? tripId;
  final int elapsedS;
  final double distanceM;
  final double currentSpeedMps;
  final double maxSpeedMps;
  final int movingDurationS;
  final int stoppedDurationS;
  final SamplingTier currentTier;
  final String? errorMessage;

  /// distance / total elapsed time (matches README's own worked example:
  /// 187.4km over 3h12m total => 58 km/h, not the 2h51m moving-time figure).
  double get averageSpeedMps => elapsedS == 0 ? 0 : distanceM / elapsedS;

  bool get isRecording => status == TripRecordingStatus.recording;
  bool get isIdle => status == TripRecordingStatus.idle;

  TripRecordingState copyWith({
    TripRecordingStatus? status,
    String? tripId,
    int? elapsedS,
    double? distanceM,
    double? currentSpeedMps,
    double? maxSpeedMps,
    int? movingDurationS,
    int? stoppedDurationS,
    SamplingTier? currentTier,
    String? errorMessage,
  }) {
    return TripRecordingState(
      status: status ?? this.status,
      tripId: tripId ?? this.tripId,
      elapsedS: elapsedS ?? this.elapsedS,
      distanceM: distanceM ?? this.distanceM,
      currentSpeedMps: currentSpeedMps ?? this.currentSpeedMps,
      maxSpeedMps: maxSpeedMps ?? this.maxSpeedMps,
      movingDurationS: movingDurationS ?? this.movingDurationS,
      stoppedDurationS: stoppedDurationS ?? this.stoppedDurationS,
      currentTier: currentTier ?? this.currentTier,
      errorMessage: errorMessage,
    );
  }
}
