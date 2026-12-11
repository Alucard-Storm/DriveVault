import 'package:drivevault/app.dart';
import 'package:drivevault/features/onboarding/presentation/onboarding_screen.dart';
import 'package:drivevault/services/database/app_database.dart';
import 'package:drivevault/shared/providers/database_provider.dart';
import 'package:drivevault/shared/providers/gps_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'features/tracking/fake_gps_service.dart';

void main() {
  testWidgets('AppShell renders all 5 destinations with Dashboard first',
      (tester) async {
    final db = AppDatabase.forTesting();
    addTearDown(db.close);
    // A fresh database would open the welcome wizard (tested separately).
    await db.appSettingsDao.setValue(onboardingDoneKey, 'true');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          gpsServiceProvider.overrideWithValue(FakeGpsService()),
        ],
        child: const DriveVaultApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('DriveVault'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Drive'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.text('Vehicle'), findsOneWidget);
    expect(find.text('Start Trip'), findsOneWidget);

    // Dispose the widget tree (and with it, Drift's stream subscriptions)
    // ourselves and advance the fake clock, so their zero-duration cleanup
    // timers actually fire before the test framework's end-of-test
    // pending-timer check (a zero-elapse pump() does not flush them).
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  });
}
