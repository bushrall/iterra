import 'package:material_ui/material_ui.dart';

/// Corner radii of the editorial design: generous rounded rectangles for
/// photographs, pills and circles for floating controls.
abstract final class EdRadius {
  static const double small = 14;
  static const double image = 22;
  static const double imageLarge = 30;
  static const double block = 34;
  static const double pill = 999;
}

/// Spacing of the editorial design (8-pt rhythm with wide gutters).
abstract final class EdSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double section = 48;

  /// Horizontal gutter of every editorial screen.
  static const double gutter = 20;

  /// Height kept free under scrolling content for the floating navigation.
  static const double navClearance = 112;
}

/// Motion of the editorial design: short, eased, never bouncy. Every
/// animation goes through [EdMotion.of] so "reduce motion" turns it off.
abstract final class EdMotion {
  static const press = Duration(milliseconds: 120);
  static const fast = Duration(milliseconds: 200);
  static const medium = Duration(milliseconds: 320);
  static const image = Duration(milliseconds: 380);
  static const entrance = Duration(milliseconds: 520);
  static const Curve ease = Cubic(.2, .8, .2, 1);
  static const Curve emphasized = Cubic(.3, 0, 0, 1);

  static Duration of(BuildContext context, Duration d) => (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : d;
}
