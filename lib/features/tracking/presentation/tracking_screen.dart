import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../vehicles/application/vehicle_providers.dart';
import '../application/trip_recording_controller.dart';
import '../application/trip_recording_state.dart';

class TrackingScreen extends ConsumerWidget {
  const TrackingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(tripRecordingControllerProvider);

    return Center(
      child: state.isRecording
          ? const _RecordingView()
          : _IdleView(errorMessage: state.errorMessage),
    );
  }
}

class _IdleView extends ConsumerWidget {
  const _IdleView({this.errorMessage});

  final String? errorMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicle = ref.watch(activeVehicleProvider);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.navigation_outlined,
              size: 64, color: AppColors.onSurfaceMuted),
          const SizedBox(height: 24),
          const Text(
            'Ready to drive',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const Text(
            'DriveVault will track your route, distance, and speed — '
            'including while your screen is off.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.onSurfaceMuted),
          ),
          if (errorMessage != null) ...[
            const SizedBox(height: 16),
            Text(errorMessage!,
                style: const TextStyle(color: AppColors.stop),
                textAlign: TextAlign.center),
          ],
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: vehicle.maybeWhen(
                data: (v) => v == null
                    ? null
                    : () => ref
                        .read(tripRecordingControllerProvider.notifier)
                        .start(vehicleId: v.id),
                orElse: () => null,
              ),
              child: const Text('Start Trip'),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordingView extends ConsumerWidget {
  const _RecordingView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(tripRecordingControllerProvider);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(formatDurationClock(state.elapsedS),
              style: AppTheme.metricLabel),
          const SizedBox(height: 4),
          Text(formatDistanceKm(state.distanceM), style: AppTheme.metricDisplay),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _MiniMetric(
                label: 'Speed',
                value: formatSpeedKmh(state.currentSpeedMps),
              ),
              _MiniMetric(
                label: 'Avg Speed',
                value: formatSpeedKmh(state.averageSpeedMps),
              ),
            ],
          ),
          const SizedBox(height: 48),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.stop,
                foregroundColor: Colors.white,
              ),
              onPressed: state.status == TripRecordingStatus.stopping
                  ? null
                  : () =>
                      ref.read(tripRecordingControllerProvider.notifier).stop(),
              child: const Text('Stop Trip'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(label, style: AppTheme.metricLabel),
      ],
    );
  }
}
