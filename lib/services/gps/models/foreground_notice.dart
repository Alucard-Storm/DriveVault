/// Copy for the Android foreground-service notification a location watch
/// runs under. Parameterized so idle-phase automatic detection can say
/// something honest ("watching for a trip") instead of the recording
/// copy claiming a trip is already being tracked.
class ForegroundNotice {
  const ForegroundNotice({required this.title, required this.text});

  final String title;
  final String text;

  static const recording = ForegroundNotice(
    title: 'DriveVault is recording a trip',
    text: 'Tracking your route in the background',
  );

  static const watching = ForegroundNotice(
    title: 'DriveVault is watching for your next trip',
    text: 'Auto-detect is on — tap to open DriveVault',
  );
}
