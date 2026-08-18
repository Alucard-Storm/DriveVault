import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../application/trip_history_providers.dart';

class TripDetailScreen extends ConsumerWidget {
  const TripDetailScreen({super.key, required this.tripId});

  final String tripId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trip = ref.watch(tripByIdProvider(tripId));

    return Scaffold(
      appBar: AppBar(title: const Text('Trip Details')),
      body: trip.when(
        data: (t) {
          if (t == null) {
            return const Center(child: Text('Trip not found'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                DateFormat.yMMMMd().add_jm().format(t.startedAt),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 24),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 20,
                crossAxisSpacing: 20,
                childAspectRatio: 2.4,
                children: [
                  StatTile(
                      label: 'Distance', value: formatDistanceKm(t.distanceM)),
                  StatTile(
                      label: 'Duration', value: formatDuration(t.durationS)),
                  StatTile(
                      label: 'Moving Time',
                      value: formatDuration(t.movingDurationS)),
                  StatTile(
                      label: 'Stopped Time',
                      value: formatDuration(t.stoppedDurationS)),
                  StatTile(
                      label: 'Average Speed',
                      value: formatSpeedKmh(t.averageSpeedMps)),
                  StatTile(
                      label: 'Maximum Speed',
                      value: formatSpeedKmh(t.maximumSpeedMps)),
                ],
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load trip: $e')),
      ),
    );
  }
}
