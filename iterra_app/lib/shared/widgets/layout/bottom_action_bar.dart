import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/theme_context.dart';

/// Sticky frosted bar at the bottom of detail and form screens.
/// The first child keeps its width; the others share the remaining space.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, bottom > 0 ? bottom : AppSpacing.lg),
          decoration: BoxDecoration(
            color: c.surface.withValues(alpha: .92),
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.smd),
                if (i == 0 && children.length > 1) children[i] else Expanded(child: children[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
