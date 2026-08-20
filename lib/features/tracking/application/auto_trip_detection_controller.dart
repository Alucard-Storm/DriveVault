import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/tracking_constants.dart';
import '../../../services/gps/models/foreground_notice.dart';
import '../../../services/gps/models/location_sample.dart';
import '../../../services/location/sampling_tier.dart';
import '../../../services/location/trip_detection_engine.dart';
import '../../../shared/providers/gps_provider.dart';
import '../../settings/application/settings_providers.dart';
import '../../vehicles/application/vehicle_providers.dart';
import 'auto_trip_detection_state.dart';
import 'trip_recording_controller.dart';
import 'trip_recording_state.dart';

final autoTripDetectionControllerProvider =
    NotifierProvider<AutoTripDetectionController, AutoTripDetectionState>(
  AutoTripDetectionController.new,
);

/// Watches for a trip starting while idle — an opt-in, always-on background
/// GPS watch gated behind Settings' "Auto-Detect Trips" toggle — and hands
/// off to [TripRecordingController] once one does. Instantiated once at app
/// startup (see `AppShell`) so it runs independent of any screen being
/// open, matching how a plain (non-autoDispose) provider stays alive for
/// the app's lifetime once read.
///
/// Recording-phase *stop* detection is handled separately, inside
/// [TripRecordingController] itself (its `_stopDetector` field) — reusing
/// its existing GPS subscription rather than running two concurrent
/// watches, which neither the real platform plugin nor `FakeGpsService`
/// support cleanly.
class AutoTripDetectionController extends Notifier<AutoTripDetectionState> {
  StreamSubscription<LocationSample>? _sub;
  TripDetectionEngine? _detector;
  Timer? _cooldownTimer;

  bool _enabled = false;
  String? _activeVehicleId;
  TripRecordingStatus _recordingStatus = TripRecordingStatus.idle;
  DateTime? _cooldownUntil;

  @override
  AutoTripDetectionState build() {
    ref.onDispose(_cleanup);

    _enabled = ref.read(autoTripDetectionEnabledProvider).value ?? false;
    _activeVehicleId = ref.read(activeVehicleProvider).value?.id;
    _recordingStatus = ref.read(tripRecordingControllerProvider).status;

    ref.listen(autoTripDetectionEnabledProvider, (_, next) {
      _enabled = next.value ?? false;
      _syncArmState();
    });
    ref.listen(activeVehicleProvider, (_, next) {
      _activeVehicleId = next.value?.id;
      _syncArmState();
    });
    ref.listen<TripRecordingStatus>(
      tripRecordingControllerProvider.select((s) => s.status),
      (previous, next) {
        _recordingStatus = next;
        if (next == TripRecordingStatus.idle &&
            previous != null &&
            previous != TripRecordingStatus.idle) {
          _enterCooldown();
        } else {
          _syncArmState();
        }
      },
    );

    // `state` isn't assignable until build() returns, but a toggle already
    // on from a previous session must still arm at startup — defer one
    // microtask so this runs immediately after, not on some later event.
    Future.microtask(_syncArmState);

    return const AutoTripDetectionState();
  }

  void _cleanup() {
    _sub?.cancel();
    _cooldownTimer?.cancel();
  }

  bool _isInCooldown() {
    final until = _cooldownUntil;
    return until != null && DateTime.now().isBefore(until);
  }

  /// The single place that decides arm/disarm and applies the resulting
  /// display state — called from every listener above except the
  /// idle-to-recording transition (which goes through [_enterCooldown]
  /// instead) and the hand-off-failure path in [_handleTripStarted] (which
  /// needs its error state to survive this method overwriting it).
  void _syncArmState() {
    if (!_enabled) {
      _stopWatching();
      _cooldownUntil = null;
      state = const AutoTripDetectionState();
      return;
    }

    if (_recordingStatus != TripRecordingStatus.idle) {
      // A trip is underway (auto- or manually-started); the idle watcher
      // has nothing to do until it ends — TripRecordingController's own
      // stop-detector owns this phase. Auto-detect is still "on" from the
      // user's perspective.
      _stopWatching();
      state = const AutoTripDetectionState(status: AutoTripDetectionStatus.armed);
      return;
    }

    if (_isInCooldown()) {
      _stopWatching();
      state = AutoTripDetectionState(
        status: AutoTripDetectionStatus.cooldown,
        cooldownUntil: _cooldownUntil,
      );
      return;
    }
    _cooldownUntil = null;

    if (_activeVehicleId == null) {
      // Nothing to attribute an auto-started trip to yet.
      _stopWatching();
      state = const AutoTripDetectionState();
      return;
    }

    _startWatching();
    state = const AutoTripDetectionState(status: AutoTripDetectionStatus.armed);
  }

  void _enterCooldown() {
    _stopWatching();
    _cooldownUntil = DateTime.now().add(kAutoDetectRearmCooldown);
    _cooldownTimer?.cancel();
    // Only a "wake me up and re-check" nudge — the actual gating decision
    // is the plain DateTime comparison in _isInCooldown/_syncArmState.
    _cooldownTimer = Timer(kAutoDetectRearmCooldown, _syncArmState);
    state = AutoTripDetectionState(
      status: AutoTripDetectionStatus.cooldown,
      cooldownUntil: _cooldownUntil,
    );
  }

  void _startWatching() {
    // Always tears down any existing subscription first rather than
    // early-returning when one is already live — makes re-arming
    // idempotent regardless of what state _sub was left in (e.g.
    // FakeGpsService/the real plugin closing our controller out from under
    // us when something else calls watch()), instead of depending on every
    // caller having already nulled it out correctly.
    _stopWatching();
    _detector =
        TripDetectionEngine(maxAcceptableAccuracyM: kAutoDetectMaxAcceptableAccuracyM);
    _sub = ref
        .read(gpsServiceProvider)
        .watch(profileForTier(SamplingTier.stationary), notice: ForegroundNotice.watching)
        .listen(_onSample, onError: _onStreamError);
  }

  void _stopWatching() {
    _sub?.cancel();
    _sub = null;
    _detector = null;
  }

  void _onSample(LocationSample sample) {
    final detector = _detector;
    if (detector == null) return;
    final event = detector.addSample(sample);
    if (event == TripDetectionEvent.tripStarted) {
      _handleTripStarted();
    }
  }

  Future<void> _handleTripStarted() async {
    _stopWatching();

    final vehicleId = _activeVehicleId;
    if (vehicleId == null) {
      _syncArmState();
      return;
    }

    await ref
        .read(tripRecordingControllerProvider.notifier)
        .start(vehicleId: vehicleId);

    final recordingState = ref.read(tripRecordingControllerProvider);
    if (!recordingState.isRecording) {
      // Hand-off failed — e.g. permission revoked at the OS level since the
      // toggle was flipped on. Surface it and re-arm rather than going
      // permanently dead.
      state = AutoTripDetectionState(
        status: AutoTripDetectionStatus.error,
        errorMessage:
            recordingState.errorMessage ?? 'Could not start the trip automatically.',
      );
      _startWatching();
    }
    // If recording did start, the recording-status listener fires next and
    // sets status to armed (watching is already stopped above).
  }

  void _onStreamError(Object error, StackTrace stackTrace) {
    // Does not touch the persisted toggle — actively polling for OS-level
    // permission revocation is out of scope, matching how OBD-II support
    // was deferred rather than half-built.
    _stopWatching();
    state = AutoTripDetectionState(
      status: AutoTripDetectionStatus.error,
      errorMessage: 'Background location stopped working: $error',
    );
  }
}
