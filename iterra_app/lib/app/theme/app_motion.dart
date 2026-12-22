import 'package:material_ui/material_ui.dart';

/// Durations and curves. All animations respect the platform's
/// "reduce motion" setting through [AppMotion.of].
abstract final class AppMotion {
  static const press = Duration(milliseconds: 110);
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 300);
  static const toast = Duration(milliseconds: 2600);
  static const plateShimmer = Duration(seconds: 6);
  static const skeleton = Duration(milliseconds: 1500);
  static const Curve ease = Cubic(.2, .8, .2, 1);

  static const double pressScale = .97;

  /// Returns [d], or zero when the user asked the OS to reduce motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : d;

  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}
