import 'package:material_ui/material_ui.dart';

/// Dark, premium automotive-dashboard palette — deliberately blue/teal
/// rather than red/orange, since DriveVault is a driving journal, not a
/// racing game.
class AppColors {
  AppColors._();

  static const background = Color(0xFF0B0F14);
  static const surface = Color(0xFF141A21);
  static const surfaceVariant = Color(0xFF1C242D);
  static const accent = Color(0xFF3DD9C7);
  static const accentDim = Color(0xFF2A9689);
  static const onSurface = Color(0xFFE6EAF0);
  static const onSurfaceMuted = Color(0xFF8B96A5);
  static const divider = Color(0xFF232B34);

  /// Used sparingly — only for the Stop control on the active-driving screen.
  static const stop = Color(0xFFE0524A);

  /// Extended palette for multi-series charts (Stats screen, speed/elevation
  /// graphs) — kept in the existing teal/blue palette rather than a chart
  /// library's default rainbow.
  static const chartSeries = <Color>[
    accent, // primary series (distance/speed)
    Color(0xFF5B8DEF), // secondary series (e.g. driving time)
    Color(0xFF9C7DE0), // tertiary series, if ever needed
  ];
  static const chartGrid = divider;
  static const chartElevationFill = Color(0x333DD9C7); // accent, low opacity
}
