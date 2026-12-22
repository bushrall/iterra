import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Named gradients. Silver is used selectively (trust marks only);
/// plum is used for the promo, live offers and the "offers to answer" widget.
abstract final class AppGradients {
  static const silver = LinearGradient(
    begin: Alignment(-1, -.18),
    end: Alignment(1, .18),
    colors: AppPalette.silverStops,
    stops: [0, .18, .34, .5, .66, .82, 1],
  );

  static const plum = LinearGradient(
    begin: Alignment(-.6, -1),
    end: Alignment(.6, 1),
    colors: [AppPalette.plumRaised, AppPalette.plum, AppPalette.plumDeep],
    stops: [0, .6, 1],
  );

  /// Price-check bar: cool blue → silver → plum.
  /// Low → high price; follows the reading direction (flips in Arabic).
  static const priceRange = LinearGradient(
    begin: AlignmentDirectional.centerStart,
    end: AlignmentDirectional.centerEnd,
    colors: [AppPalette.coolBlue, Color(0xFF9EA1A6), AppPalette.plum],
  );

  static LinearGradient plate(Color top, Color bottom, int variant) => switch (variant % 3) {
        1 => LinearGradient(begin: const Alignment(.4, -1), end: const Alignment(-.4, 1), colors: [top, bottom]),
        2 => LinearGradient(begin: const Alignment(-1, -.6), end: const Alignment(1, .6), colors: [bottom, top]),
        _ => LinearGradient(begin: const Alignment(-.4, -1), end: const Alignment(.4, 1), colors: [top, bottom]),
      };
}
