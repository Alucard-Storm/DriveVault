import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/theme/app_colors.dart';
import '../../../services/database/app_database.dart';
import '../../../shared/providers/database_provider.dart';
import '../../settings/presentation/timeline_import_flow.dart';
import '../../vehicles/application/vehicle_providers.dart';

const onboardingDoneKey = 'onboarding_done';

/// Shows the welcome wizard on the very first launch, then [child].
///
/// First launch = the wizard never finished, no trip is recorded and there is
/// at most the placeholder vehicle the database seeds on creation, so people
/// who already use the app never see it. Decided once at startup: the wizard
/// changes that vehicle, which must not make it vanish halfway.
class OnboardingGate extends ConsumerStatefulWidget {
  const OnboardingGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends ConsumerState<OnboardingGate> {
  late final Future<bool> _needed = _check();
  var _finished = false;

  Future<bool> _check() async {
    final done =
        await ref.read(appSettingsDaoProvider).getValue(onboardingDoneKey);
    final vehicles = await ref.read(vehicleDaoProvider).getAllVehicles();
    final trips = await ref.read(tripDaoProvider).getAllTrips();
    return done != 'true' && trips.isEmpty && vehicles.length <= 1;
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) return widget.child;
    return FutureBuilder<bool>(
      future: _needed,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Scaffold(body: SizedBox.expand());
        }
        return snapshot.data!
            ? OnboardingScreen(onDone: () => setState(() => _finished = true))
            : widget.child;
      },
    );
  }
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  var _step = 0;
  var _busy = false;
  var _triedImport = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _saveVehicle() async {
    setState(() => _busy = true);
    final dao = ref.read(vehicleDaoProvider);
    final name = _name.text.trim();
    // shortcut: make/model stay blank and year is today's; the Vehicle tab's
    // add-vehicle form is where the details get filled in, if ever.
    // The database seeds a placeholder vehicle (Skoda Fabia) on creation;
    // the person's own vehicle takes its place rather than joining it.
    final placeholder = (await dao.getAllVehicles()).firstOrNull;
    final id = placeholder?.id ?? const Uuid().v4();
    if (placeholder != null) {
      await dao.updateVehicle(
        id,
        VehiclesCompanion(
          name: Value(name),
          make: const Value(''),
          model: const Value(''),
          year: Value(DateTime.now().year),
        ),
      );
    } else {
      await dao.insertVehicle(VehiclesCompanion.insert(
        id: id,
        name: name,
        make: '',
        model: '',
        year: DateTime.now().year,
      ));
    }
    await ref.read(setActiveVehicleProvider)(id);
    if (mounted) {
      setState(() {
        _busy = false;
        _step = 2;
      });
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    await pickAndImportTimeline(context);
    if (mounted) {
      setState(() {
        _busy = false;
        _triedImport = true;
      });
    }
  }

  Future<void> _finish() async {
    await ref.read(appSettingsDaoProvider).setValue(onboardingDoneKey, 'true');
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    // Kept alive so the import can read the vehicle created in step 2.
    ref.watch(activeVehicleProvider);
    final text = Theme.of(context).textTheme;

    final (icon, title, body, extra, actions) = switch (_step) {
      0 => (
          Icons.shield_outlined,
          'Welcome to DriveVault',
          'A private driving journal. Your trips are recorded on this phone, '
              'work without internet, and stay here unless you choose '
              'otherwise.',
          const <Widget>[],
          [
            FilledButton(
              onPressed: () => setState(() => _step = 1),
              child: const Text('Get started'),
            ),
          ],
        ),
      1 => (
          Icons.directions_car_outlined,
          'Your vehicle',
          'What do you call it? You can add details and more vehicles later.',
          [
            TextField(
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration:
                  const InputDecoration(labelText: 'Name (e.g. My Fabia)'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          [
            FilledButton(
              onPressed:
                  _busy || _name.text.trim().isEmpty ? null : _saveVehicle,
              child: const Text('Continue'),
            ),
          ],
        ),
      _ => (
          Icons.history_outlined,
          'Bring in past drives',
          'Have a Google Maps Timeline export? Import it to fill your history. '
              'It is read on this phone and never uploaded. You can also do '
              'this later in Settings.',
          const <Widget>[],
          [
            FilledButton(
              onPressed: _busy ? null : _import,
              child: const Text('Choose Timeline file'),
            ),
            TextButton(
              onPressed: _busy ? null : _finish,
              child: Text(_triedImport ? 'Finish' : 'Skip for now'),
            ),
          ],
        ),
    };

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(icon, size: 64, color: AppColors.accent),
              const SizedBox(height: 24),
              Text(title, style: text.headlineMedium),
              const SizedBox(height: 12),
              Text(body,
                  style: text.bodyLarge
                      ?.copyWith(color: AppColors.onSurfaceMuted)),
              if (extra.isNotEmpty) ...[const SizedBox(height: 24), ...extra],
              const Spacer(),
              for (final a in actions) ...[a, const SizedBox(height: 8)],
            ],
          ),
        ),
      ),
    );
  }
}
