import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/tracking_constants.dart';
import '../../../services/database/app_database.dart';
import '../../../services/gps/models/foreground_notice.dart';
import '../../../services/gps/models/location_permission_result.dart';
import '../../../services/gps/models/location_sample.dart';
import '../../../services/location/sampling_tier.dart';
import '../../../services/location/trip_detection_engine.dart';
import '../../../services/location/trip_recording_engine.dart';
import '../../../shared/providers/database_provider.dart';
import '../../../shared/providers/gps_provider.dart';
import '../../settings/application/settings_providers.dart';
import 'trip_recording_state.dart';

final tripRecordingControllerProvider =
    NotifierProvider<TripRecordingController, TripRecordingState>(
  TripRecordingController.new,
);

/// Orchestrates a single trip's recording lifecycle: subscribes to GPS,
/// feeds samples through [TripRecordingEngine], batches trip_points writes,
/// and persists the trip summary on stop.
class TripRecordingController extends Notifier<TripRecordingState> {
  TripRecordingEngine? _engine;

  /// Only non-null when the auto-detect setting was on at the moment this
  /// trip started (captured once, not re-read live — see
  /// AutoTripDetectionController's design notes). Watches for this trip
  /// ending, regardless of whether the trip itself was started manually or
  /// automatically — "I forgot to press Stop" is half the feature's value.
  TripDetectionEngine? _stopDetector;
  StreamSubscription<LocationSample>? _positionSub;
  Timer? _tickTimer;
  DateTime? _startedAt;
  SamplingTier? _activeStreamTier;
  SamplingTier? _candidateTier;
  int _candidateTierCount = 0;
  int _ticksSinceFlush = 0;
  final List<TripPointsCompanion> _pendingPoints = [];

  static const _flushEveryTicks = 10; // ~10s
  static const _flushEveryPoints = 20;

  @override
  TripRecordingState build() {
    ref.onDispose(_cleanup);
    return const TripRecordingState();
  }

  void _cleanup() {
    _positionSub?.cancel();
    _tickTimer?.cancel();
  }

  Future<void> start({required String vehicleId}) async {
    if (!state.isIdle) return;

    final gps = ref.read(gpsServiceProvider);
    final permission = await gps.ensurePermission();
    if (permission == LocationPermissionResult.denied) {
      state = state.copyWith(
        errorMessage: 'Location permission is required to record a trip.',
      );
      return;
    }

    final tripId = const Uuid().v4();
    final startedAt = DateTime.now();
    await ref.read(tripDaoProvider).startTrip(
          id: tripId,
          vehicleId: vehicleId,
          startedAt: startedAt,
        );

    _engine = TripRecordingEngine();
    // Deliberate one-shot snapshot of whatever's currently cached, not a
    // live watch (toggling the setting mid-trip must not orphan a trip
    // with nothing left to stop it, nor retroactively attach a stopper to
    // a trip the user is watching manually — see AutoTripDetectionController's
    // design notes) and NOT an awaited `.future` either: a StreamProvider's
    // `.future` only resolves once something actively subscribes to pump
    // it, which nothing here guarantees — awaiting it hung indefinitely in
    // tests that don't happen to have AutoTripDetectionController alive.
    // `.value` degrades safely to "off" if the setting hasn't loaded yet —
    // notably right after cold app start, before AutoTripDetectionController's
    // own build() has had a microtask to resolve it. A trip started that
    // early gets no stop-detector for its entire duration (falls back to
    // manual Stop, today's existing behavior) rather than hanging. Rare in
    // practice since the setting is almost always already resolved by the
    // time a user reaches the Start Trip button.
    final autoDetectOn = ref.read(autoTripDetectionEnabledProvider).value ?? false;
    _stopDetector = autoDetectOn
        ? TripDetectionEngine.tracking(maxAcceptableAccuracyM: kAutoDetectMaxAcceptableAccuracyM)
        : null;
    _startedAt = startedAt;
    _pendingPoints.clear();
    _candidateTier = null;
    _candidateTierCount = 0;
    _ticksSinceFlush = 0;

    state = TripRecordingState(
      status: TripRecordingStatus.recording,
      tripId: tripId,
    );

    _subscribeToTier(SamplingTier.stationary);
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  Future<void> stop() async {
    if (!state.isRecording) return;
    state = state.copyWith(status: TripRecordingStatus.stopping);

    await _positionSub?.cancel();
    _positionSub = null;
    _tickTimer?.cancel();
    _tickTimer = null;

    await _flushPoints();

    final engine = _engine;
    final tripId = state.tripId;
    final startedAt = _startedAt;
    if (engine != null && tripId != null && startedAt != null) {
      final endedAt = DateTime.now();
      final durationS = endedAt.difference(startedAt).inSeconds;
      final averageSpeedMps =
          durationS == 0 ? 0.0 : engine.distanceM / durationS;
      final lastSample = engine.lastAccepted;

      await ref.read(tripDaoProvider).finalizeTrip(
            id: tripId,
            endedAt: endedAt,
            distanceM: engine.distanceM,
            durationS: durationS,
            movingDurationS: engine.movingDurationS,
            stoppedDurationS: engine.stoppedDurationS,
            averageSpeedMps: averageSpeedMps,
            maximumSpeedMps: engine.maxSpeedMps,
            endLat: lastSample?.latitude,
            endLng: lastSample?.longitude,
          );
    }

    _engine = null;
    _stopDetector = null;
    _startedAt = null;
    state = const TripRecordingState();
  }

  void _subscribeToTier(SamplingTier tier) {
    _positionSub?.cancel();
    _activeStreamTier = tier;
    final gps = ref.read(gpsServiceProvider);
    _positionSub = gps
        .watch(profileForTier(tier), notice: ForegroundNotice.recording)
        .listen(_onSample);
  }

  void _onSample(LocationSample sample) {
    final engine = _engine;
    final tripId = state.tripId;
    if (engine == null || tripId == null) return;

    final isFirstSample = engine.lastAccepted == null;
    final accepted = engine.addSample(sample);
    if (accepted && isFirstSample) {
      ref.read(tripDaoProvider).setStartLocation(
            id: tripId,
            lat: sample.latitude,
            lng: sample.longitude,
          );
    }
    if (accepted) {
      _pendingPoints.add(TripPointsCompanion.insert(
        tripId: tripId,
        timestamp: sample.timestamp,
        latitude: sample.latitude,
        longitude: sample.longitude,
        speedMps: Value(sample.speedMps),
        altitudeM: Value(sample.altitudeM),
        accuracyM: Value(sample.accuracyM),
      ));
      if (_pendingPoints.length >= _flushEveryPoints) {
        _flushPoints();
      }
    }

    _maybeSwitchTier(sample.speedMps ?? 0);

    // Fed unconditionally, not gated on `accepted` — TripDetectionEngine
    // has its own independent accuracy gate, and `accepted` also encodes
    // GPS-jump-implausibility checks that have nothing to do with stop
    // detection; piggybacking on it would silently couple two unrelated
    // concerns.
    final stopDetector = _stopDetector;
    if (stopDetector != null) {
      final event = stopDetector.addSample(sample);
      if (event == TripDetectionEvent.tripEnded) {
        _stopDetector = null;
        scheduleMicrotask(stop);
      }
    }

    state = state.copyWith(
      distanceM: engine.distanceM,
      currentSpeedMps: engine.currentSpeedMps,
      maxSpeedMps: engine.maxSpeedMps,
      movingDurationS: engine.movingDurationS,
      stoppedDurationS: engine.stoppedDurationS,
      currentTier: tierForSpeed(sample.speedMps ?? 0),
    );
  }

  /// Only switches the live GPS stream to a new sampling tier once several
  /// consecutive samples confirm it, to avoid thrashing at tier boundaries.
  void _maybeSwitchTier(double speedMps) {
    final tier = tierForSpeed(speedMps);
    if (tier == _activeStreamTier) {
      _candidateTier = null;
      _candidateTierCount = 0;
      return;
    }
    if (_candidateTier == tier) {
      _candidateTierCount++;
    } else {
      _candidateTier = tier;
      _candidateTierCount = 1;
    }
    if (_candidateTierCount >= kTierChangeDebounceSamples) {
      _candidateTier = null;
      _candidateTierCount = 0;
      _subscribeToTier(tier);
    }
  }

  void _onTick() {
    final startedAt = _startedAt;
    if (startedAt == null) return;
    state = state.copyWith(
      elapsedS: DateTime.now().difference(startedAt).inSeconds,
    );
    _ticksSinceFlush++;
    if (_ticksSinceFlush >= _flushEveryTicks && _pendingPoints.isNotEmpty) {
      _flushPoints();
    }
  }

  Future<void> _flushPoints() async {
    if (_pendingPoints.isEmpty) return;
    final toFlush = List<TripPointsCompanion>.from(_pendingPoints);
    _pendingPoints.clear();
    _ticksSinceFlush = 0;
    await ref.read(tripDaoProvider).insertTripPointsBatch(toFlush);
  }
}
