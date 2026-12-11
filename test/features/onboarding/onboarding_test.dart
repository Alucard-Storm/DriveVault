import 'package:drivevault/features/onboarding/presentation/onboarding_screen.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const MaterialApp(home: OnboardingGate(child: Text('home'))),
  ));
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  testWidgets('first launch: name the vehicle, skip the import, land on home',
      (tester) async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    await _pump(tester, db);

    expect(find.text('Welcome to DriveVault'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    // A name is required before continuing.
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
          .onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'My Fabia');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Bring in past drives'), findsOneWidget);
    await tester.tap(find.text('Skip for now'));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    final vehicles = await db.vehicleDao.getAllVehicles();
    // The seeded placeholder is renamed, not joined by a second vehicle.
    expect(vehicles.map((v) => v.name), ['My Fabia']);
    expect(await db.appSettingsDao.getValue(onboardingDoneKey), 'true');
    await _close(tester);
  });

  testWidgets('people who already have trips skip the wizard',
      (tester) async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    final vehicle = (await db.vehicleDao.getAllVehicles()).single;
    await db.tripDao.startTrip(
      id: 't',
      vehicleId: vehicle.id,
      startedAt: DateTime(2026, 1, 1),
    );
    await _pump(tester, db);
    expect(find.text('home'), findsOneWidget);
    await _close(tester);
  });

  testWidgets('a finished wizard is not shown again', (tester) async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    await db.appSettingsDao.setValue(onboardingDoneKey, 'true');
    await _pump(tester, db);
    expect(find.text('home'), findsOneWidget);
    await _close(tester);
  });
}
