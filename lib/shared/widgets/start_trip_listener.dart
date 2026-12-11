import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/tracking/application/trip_recording_controller.dart';
import '../../features/vehicles/application/vehicle_providers.dart';
import 'app_shell.dart';

const launchChannel = MethodChannel('com.example.drivevault/launch');

/// Starts a trip when the home-screen widget or the Quick Settings tile opens
/// the app. Android keeps the request until asked (cold start) or calls us
/// (app already running). Opens the app instead of recording from the
/// background, since Android blocks starting location tracking that way.
class StartTripListener extends ConsumerStatefulWidget {
  const StartTripListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<StartTripListener> createState() => _StartTripListenerState();
}

class _StartTripListenerState extends ConsumerState<StartTripListener> {
  @override
  void initState() {
    super.initState();
    launchChannel.setMethodCallHandler((call) async {
      if (call.method == 'startTripRequested') await _check();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    launchChannel.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> _check() async {
    final bool wanted;
    try {
      wanted =
          await launchChannel.invokeMethod<bool>('consumeStartTrip') ?? false;
    } on MissingPluginException {
      return; // not Android (or a test without the channel)
    }
    if (!wanted || !mounted) return;

    ref.read(selectedTabIndexProvider.notifier).state = 1; // Drive tab
    final vehicle = await ref.read(activeVehicleProvider.future);
    final recorder = ref.read(tripRecordingControllerProvider.notifier);
    if (vehicle == null ||
        ref.read(tripRecordingControllerProvider).isRecording) {
      return;
    }
    await recorder.start(vehicleId: vehicle.id);
  }

  @override
  Widget build(BuildContext context) {
    // Subscribed so `.future` in _check resolves even if nothing else is
    // listening to the vehicle yet.
    ref.watch(activeVehicleProvider);
    return widget.child;
  }
}
