import '../../core/constants/tracking_constants.dart';
import '../../core/utils/geo_utils.dart';
import '../gps/models/location_sample.dart';

/// Pure trip-recording math: accumulates distance, moving/stopped duration,
/// and max speed from a sequence of [LocationSample]s. Has no dependency on
/// any location plugin, so it's fully exercisable with synthetic data.
class TripRecordingEngine {
  double _distanceM = 0;
  int _movingDurationS = 0;
  int _stoppedDurationS = 0;
  double _maxSpeedMps = 0;
  LocationSample? _lastAccepted;

  double get distanceM => _distanceM;
  int get movingDurationS => _movingDurationS;
  int get stoppedDurationS => _stoppedDurationS;
  double get maxSpeedMps => _maxSpeedMps;
  LocationSample? get lastAccepted => _lastAccepted;
  double get currentSpeedMps => _lastAccepted?.speedMps ?? 0;

  /// Feeds one sample into the engine. Returns true if it was accepted and
  /// changed accumulated state; false if it was rejected as jitter/outlier.
  bool addSample(LocationSample sample) {
    if (sample.accuracyM != null &&
        sample.accuracyM! > kMaxAcceptableAccuracyM) {
      return false;
    }

    final previous = _lastAccepted;
    if (previous == null) {
      _lastAccepted = sample;
      _trackMaxSpeed(sample);
      return true;
    }

    final elapsedS =
        sample.timestamp.difference(previous.timestamp).inMilliseconds /
            1000.0;
    if (elapsedS <= 0) return false;

    final rawDistanceM = haversineDistanceMeters(
      lat1: previous.latitude,
      lng1: previous.longitude,
      lat2: sample.latitude,
      lng2: sample.longitude,
    );

    final impliedSpeedMps = rawDistanceM / elapsedS;
    if (impliedSpeedMps > kMaxPlausibleJumpSpeedMps) {
      // GPS glitch: a jump too fast to be real. Drop it without moving the
      // baseline, so the next real sample is still compared to solid ground.
      return false;
    }

    if (rawDistanceM >= kMinMeaningfulMoveM) {
      _distanceM += rawDistanceM;
    }

    final speedForClassification = sample.speedMps ?? impliedSpeedMps;
    final wholeSeconds = elapsedS.round();
    if (speedForClassification >= kMovingSpeedThresholdMps) {
      _movingDurationS += wholeSeconds;
    } else {
      _stoppedDurationS += wholeSeconds;
    }

    _trackMaxSpeed(sample);
    _lastAccepted = sample;
    return true;
  }

  void _trackMaxSpeed(LocationSample sample) {
    final speed = sample.speedMps;
    if (speed != null &&
        speed <= kMaxPlausibleSpeedMps &&
        speed > _maxSpeedMps) {
      _maxSpeedMps = speed;
    }
  }
}
