import 'dart:convert';

import 'package:drivevault/features/settings/application/settings_providers.dart';
import 'package:drivevault/features/settings/presentation/settings_screen.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/services/gps/models/location_permission_result.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:drivevault/shared/providers/gps_provider.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tracking/fake_gps_service.dart';

class _FakeFileSelector extends FileSelectorPlatform {
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async =>
      XFile.fromData(utf8.encode(jsonEncode([
        {
          'startTime': '2024-03-02T09:00:00.000Z',
          'endTime': '2024-03-02T09:20:00.000Z',
          'activity': {
            'start': 'geo:10.0,20.0',
            'end': 'geo:10.1,20.0',
            'topCandidate': {'type': 'in passenger vehicle'},
          },
        },
      ])));
}

void main() {
  testWidgets('Import Google Timeline saves the drives after confirming',
      (tester) async {
    FileSelectorPlatform.instance = _FakeFileSelector();
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import Google Timeline'));
    // Parsing runs on a real isolate, which fake test time can't advance.
    await tester.runAsync(() => Future.delayed(const Duration(seconds: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(find.text('Imported 1 drives, skipped 0.'), findsOneWidget);
    expect(await db.tripDao.getAllTrips(), hasLength(1));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });

  group('SettingsScreen — Auto-Detect Trips toggle', () {
    late AppDatabase db;
    late FakeGpsService fakeGps;
    late ProviderContainer container;

    Future<void> pumpSettings(WidgetTester tester) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
    }

    tearDown(() async {
      container.dispose();
      await fakeGps.close();
      await db.close();
    });

    testWidgets(
        'toggling ON without "Always" permission shows an explanatory '
        'dialog and does not persist', (tester) async {
      db = AppDatabase.forTesting();
      fakeGps = FakeGpsService(permissionResult: LocationPermissionResult.whileInUse);
      container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        gpsServiceProvider.overrideWithValue(fakeGps),
      ]);

      await pumpSettings(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('Background location needed'), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(
        await container.read(autoTripDetectionEnabledProvider.future),
        isFalse,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });

    testWidgets('toggling ON with "Always" permission persists',
        (tester) async {
      db = AppDatabase.forTesting();
      fakeGps = FakeGpsService(permissionResult: LocationPermissionResult.always);
      container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        gpsServiceProvider.overrideWithValue(fakeGps),
      ]);

      await pumpSettings(tester);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();

      expect(find.text('Background location needed'), findsNothing);
      expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(
        await container.read(autoTripDetectionEnabledProvider.future),
        isTrue,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });
  });
}
