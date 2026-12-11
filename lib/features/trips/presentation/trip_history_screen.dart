import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../application/trip_history_providers.dart';
import 'trip_detail_screen.dart';

class TripHistoryScreen extends ConsumerWidget {
  const TripHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trips = ref.watch(tripHistoryProvider);

    return CustomScrollView(
      slivers: [
        const SliverAppBar(title: Text('Trip History'), floating: true),
        trips.when(
          data: (list) => list.isEmpty
              ? const SliverFillRemaining(
                  child: Center(
                    child: Text('No trips yet',
                        style: TextStyle(color: AppColors.onSurfaceMuted)),
                  ),
                )
              : SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final trip = list[index];
                      return ListTile(
                        title: Text(
                            DateFormat.yMMMd().add_jm().format(trip.startedAt)),
                        subtitle: Text(formatDistanceKm(trip.distanceM)),
                        trailing: Text(formatDuration(trip.durationS)),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TripDetailScreen(tripId: trip.id),
                          ),
                        ),
                      );
                    },
                    childCount: list.length,
                  ),
                ),
          loading: () => const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => SliverFillRemaining(
            child: Center(child: Text('Could not load trips: $e')),
          ),
        ),
      ],
    );
  }
}
