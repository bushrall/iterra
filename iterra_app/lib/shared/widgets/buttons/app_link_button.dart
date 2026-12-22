import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Small "See all ›" link.
class AppLinkButton extends StatelessWidget {
  const AppLinkButton({super.key, required this.label, required this.onPressed, this.color, this.showChevron = true});

  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final style = context.text.link.copyWith(color: color);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: style),
            if (showChevron) ...[const SizedBox(width: 2), AppIcon(AppIcons.forward, size: 12, color: style.color, strokeWidth: 2.2)],
          ]),
        ),
      ),
    );
  }
}
