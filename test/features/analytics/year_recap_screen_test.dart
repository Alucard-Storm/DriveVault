import 'package:drivevault/features/analytics/application/analytics_providers.dart';
import 'package:drivevault/features/analytics/presentation/year_recap_screen.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Trip _trip(String id, DateTime at, double km) => Trip(
      id: id,
      vehicleId: 'v',
      startedAt: at,
      endedAt: at.add(const Duration(minutes: 30)),
      distanceM: km * 1000,
      durationS: 1800,
      movingDurationS: 0,
      stoppedDurationS: 0,
      averageSpeedMps: 0,
      maximumSpeedMps: 0,
      createdAt: at,
    );

Future<void> _show(WidgetTester tester, List<Trip> trips) async {
  final db = AppDatabase.forTesting();
  addTearDown(db.close);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      allTripsProvider.overrideWith((ref) async => trips),
    ],
    child: const MaterialApp(home: YearRecapScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the latest year, with a switch to earlier ones',
      (tester) async {
    await _show(tester, [
      _trip('a', DateTime(2026, 3, 2), 100),
      _trip('b', DateTime(2025, 5, 2), 40),
    ]);
    expect(find.text('2026 in driving'), findsOneWidget);
    expect(find.text('100.0 km'), findsWidgets);

    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();
    expect(find.text('2025 in driving'), findsOneWidget);
    expect(find.text('40.0 km'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  testWidgets('with no trips it says so instead of showing zeros',
      (tester) async {
    await _show(tester, const []);
    expect(find.textContaining('Drive or import some trips'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
