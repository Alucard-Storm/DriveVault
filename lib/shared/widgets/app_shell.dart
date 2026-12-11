import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../features/analytics/presentation/stats_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/tracking/application/auto_trip_detection_controller.dart';
import '../../features/tracking/presentation/tracking_screen.dart';
import '../../features/trips/presentation/trip_history_screen.dart';
import '../../features/vehicles/presentation/vehicle_screen.dart';
import 'start_trip_listener.dart';

final selectedTabIndexProvider = StateProvider<int>((ref) => 0);

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  static const _screens = [
    DashboardScreen(),
    TrackingScreen(),
    TripHistoryScreen(),
    StatsScreen(),
    VehicleScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // `read`, not `watch` — this is purely the app-lifetime activation
    // point for background auto-detection; watching it would couple
    // IndexedStack rebuilds to every arm/disarm state change.
    ref.read(autoTripDetectionControllerProvider.notifier);

    final index = ref.watch(selectedTabIndexProvider);

    return StartTripListener(
      child: Scaffold(
        body: SafeArea(
          child: IndexedStack(index: index, children: _screens),
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: index,
          onTap: (i) => ref.read(selectedTabIndexProvider.notifier).state = i,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.navigation_outlined),
              activeIcon: Icon(Icons.navigation),
              label: 'Drive',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.history_outlined),
              activeIcon: Icon(Icons.history),
              label: 'History',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart_outlined),
              activeIcon: Icon(Icons.bar_chart),
              label: 'Stats',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.directions_car_outlined),
              activeIcon: Icon(Icons.directions_car),
              label: 'Vehicle',
            ),
          ],
        ),
      ),
    );
  }
}
