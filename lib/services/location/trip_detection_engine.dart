import '../../core/constants/tracking_constants.dart';
import '../../core/utils/geo_utils.dart';
import '../gps/models/location_sample.dart';

enum TripDetectionState { idle, candidateStart, tripping, candidateStop }

enum TripDetectionEvent { none, tripStarted, tripEnded }

/// Pure decision logic for "has a trip started/ended", given a sequence of
/// [LocationSample]s from background location monitoring. Driven by
/// `AutoTripDetectionController` during the idle phase (default constructor,
/// watching for a trip to start) and by `TripRecordingController`'s own
/// stop-detector during the recording phase ([TripDetectionEngine.tracking],
/// watching an already-underway trip for when it ends).
///
/// Duration-based thresholds rather than sample-count, unlike
/// `TripRecordingEngine`'s tier-change debounce (safe there since it runs
/// within an already-recording trip at a roughly-known sampling interval).
/// Background detection samples at wildly different rates depending on
/// tier, so a duration computed from the samples' own timestamps is
/// rate-invariant.
class TripDetectionEngine {
  TripDetectionEngine({this.maxAcceptableAccuracyM = kMaxAcceptableAccuracyM});

  /// Starts directly in [TripDetectionState.tripping] rather than [idle] —
  /// for a stop-only detector attached to a trip already known to be
  /// underway (manually or automatically started), which doesn't need to
  /// re-derive "has this trip started" from scratch. `_lastSample` stays
  /// null initially; that's safe since `_isMoving` only falls back to it
  /// when a sample has no reported speed, and real GPS fixes always report
  /// one — worst case costs one extra sample before `candidateStop` begins.
  TripDetectionEngine.tracking({this.maxAcceptableAccuracyM = kMaxAcceptableAccuracyM})
      : _state = TripDetectionState.tripping;

  /// Looser than the default for a detector built with
  /// [kAutoDetectMaxAcceptableAccuracyM] — automatic detection tolerates
  /// noisier fixes than [TripRecordingEngine]'s meter-level distance
  /// accumulation needs, since it only has to resolve a 100m-scale
  /// displacement over 45+ seconds.
  final double maxAcceptableAccuracyM;

  TripDetectionState _state = TripDetectionState.idle;
  LocationSample? _lastSample;
  LocationSample? _candidateStartAnchor;
  DateTime? _candidateStartSince;
  DateTime? _candidateStopSince;

  TripDetectionState get state => _state;

  /// Feeds one sample into the state machine. A low-accuracy sample is
  /// rejected outright — ignored entirely, state and last-known-good
  /// sample both left untouched — the same accuracy guard as
  /// `TripRecordingEngine`.
  TripDetectionEvent addSample(LocationSample sample) {
    if (sample.accuracyM != null &&
        sample.accuracyM! > maxAcceptableAccuracyM) {
      return TripDetectionEvent.none;
    }

    final moving = _isMoving(sample);
    var event = TripDetectionEvent.none;

    switch (_state) {
      case TripDetectionState.idle:
        if (moving) {
          _state = TripDetectionState.candidateStart;
          _candidateStartAnchor = sample;
          _candidateStartSince = sample.timestamp;
        }

      case TripDetectionState.candidateStart:
        if (!moving) {
          _state = TripDetectionState.idle;
          _candidateStartAnchor = null;
          _candidateStartSince = null;
        } else {
          final anchor = _candidateStartAnchor!;
          final elapsed = sample.timestamp.difference(_candidateStartSince!);
          final displacementM = haversineDistanceMeters(
            lat1: anchor.latitude,
            lng1: anchor.longitude,
            lat2: sample.latitude,
            lng2: sample.longitude,
          );
          if (elapsed >= kTripStartMinDuration &&
              displacementM >= kTripStartMinDisplacementM) {
            _state = TripDetectionState.tripping;
            _candidateStartAnchor = null;
            _candidateStartSince = null;
            event = TripDetectionEvent.tripStarted;
          }
        }

      case TripDetectionState.tripping:
        if (!moving) {
          _state = TripDetectionState.candidateStop;
          _candidateStopSince = sample.timestamp;
        }

      case TripDetectionState.candidateStop:
        if (moving) {
          _state = TripDetectionState.tripping;
          _candidateStopSince = null;
        } else {
          final elapsed = sample.timestamp.difference(_candidateStopSince!);
          if (elapsed >= kTripEndMinDuration) {
            _state = TripDetectionState.idle;
            _candidateStopSince = null;
            event = TripDetectionEvent.tripEnded;
          }
        }
    }

    _lastSample = sample;
    return event;
  }

  /// A reported speed is trusted directly; otherwise movement is implied
  /// from displacement since the last accepted sample — same fallback
  /// `TripRecordingEngine` uses for speed classification.
  bool _isMoving(LocationSample sample) {
    if (sample.speedMps != null) {
      return sample.speedMps! >= kMovingSpeedThresholdMps;
    }
    final previous = _lastSample;
    if (previous == null) return false;

    final elapsedS =
        sample.timestamp.difference(previous.timestamp).inMilliseconds /
            1000.0;
    if (elapsedS <= 0) return false;

    final distanceM = haversineDistanceMeters(
      lat1: previous.latitude,
      lng1: previous.longitude,
      lat2: sample.latitude,
      lng2: sample.longitude,
    );
    return (distanceM / elapsedS) >= kMovingSpeedThresholdMps;
  }
}
