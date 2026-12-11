import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';
import 'shared/widgets/app_shell.dart';

class DriveVaultApp extends StatelessWidget {
  const DriveVaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DriveVault',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const OnboardingGate(child: AppShell()),
    );
  }
}
