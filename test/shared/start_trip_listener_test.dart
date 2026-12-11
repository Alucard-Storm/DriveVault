import 'package:drivevault/features/tracking/application/trip_recording_controller.dart';
import 'package:drivevault/features/vehicles/application/vehicle_providers.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:drivevault/shared/providers/gps_provider.dart';
import 'package:drivevault/shared/widgets/app_shell.dart';
import 'package:drivevault/shared/widgets/start_trip_listener.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/tracking/fake_gps_service.dart';

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required bool wanted,
  }) async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    final vehicle = (await tester.runAsync(db.vehicleDao.getAllVehicles))!
        .first;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      launchChannel,
      (call) async => call.method == 'consumeStartTrip' ? wanted : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        launchChannel,
        null,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          gpsServiceProvider.overrideWithValue(FakeGpsService()),
          // The seeded vehicle, without a live database stream.
          activeVehicleProvider.overrideWith((ref) => Stream.value(vehicle)),
        ],
        child: const MaterialApp(home: StartTripListener(child: SizedBox())),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SizedBox)),
    );
    // Database work runs in real time; give it up to a few seconds.
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      if (container.read(tripRecordingControllerProvider).isRecording) break;
    }
    return container;
  }

  Future<void> close(WidgetTester tester, ProviderContainer c) async {
    await tester.runAsync(
      () => c.read(tripRecordingControllerProvider.notifier).stop(),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('a start-trip request opens the Drive tab and starts recording',
      (tester) async {
    final c = await pump(tester, wanted: true);
    expect(c.read(selectedTabIndexProvider), 1);
    expect(c.read(tripRecordingControllerProvider).isRecording, isTrue);
    await close(tester, c);
  });

  testWidgets('without a request nothing happens', (tester) async {
    final c = await pump(tester, wanted: false);
    expect(c.read(selectedTabIndexProvider), 0);
    expect(c.read(tripRecordingControllerProvider).isRecording, isFalse);
    await close(tester, c);
  });
}
