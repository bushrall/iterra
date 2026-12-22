import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_gradients.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Brushed-silver badge ("Hidden gem", "Second life"). Silver is reserved
/// for trust and special marks.
class GemBadge extends StatelessWidget {
  const GemBadge({super.key, required this.text, this.icon});
  final String text;
  final AppIcons? icon;

  @override
  Widget build(BuildContext context) {
    final style = context.text.label.copyWith(color: AppPalette.silverInk);
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        gradient: AppGradients.silver,
        borderRadius: AppRadius.pillAll,
        boxShadow: [BoxShadow(color: AppOverlays.softShadow, blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[AppIcon(icon!, size: 12, color: AppPalette.silverInk), const SizedBox(width: 5)],
        Text(text, style: style),
      ]),
    );
  }
}
