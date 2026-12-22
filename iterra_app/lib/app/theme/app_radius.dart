import 'package:material_ui/material_ui.dart';

/// Corner radii. 999 pills · 28 hero cards & sheets · 22 cards · 18 photos ·
/// 14 small · circles for icon buttons.
abstract final class AppRadius {
  static const double xs = 6;
  static const double sm = 14;
  static const double input = 16;
  static const double photo = 18;
  static const double tile = 20;
  static const double card = 22;
  static const double panel = 24;
  static const double hero = 28;
  static const double pill = 999;

  static BorderRadius circular(double r) => BorderRadius.circular(r);
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
  static const BorderRadius sheetTop = BorderRadius.vertical(top: Radius.circular(hero));
}

/// Hairline thicknesses.
abstract final class AppBorders {
  static const double hairline = 1;
  static const double focus = 1.5;
  static const double selected = 2;
}
