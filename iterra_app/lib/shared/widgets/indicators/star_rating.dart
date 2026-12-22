import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Read-only row of five stars.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.rating, this.size = 12, this.color});
  final double rating;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final col = color ?? context.colors.textPrimary;
    return Semantics(
      label: '${rating.toStringAsFixed(1)} / 5',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var k = 1; k <= 5; k++)
          Padding(
            padding: const EdgeInsets.only(right: 1),
            child: AppIcon(k <= rating.round() ? AppIcons.starFilled : AppIcons.star, size: size, color: col),
          ),
      ]),
    );
  }
}
