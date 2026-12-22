import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Pill chip: filter, choice, or removable ("× Clothing").
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.onTap,
    this.selected = false,
    this.icon,
    this.removable = false,
    this.count,
    this.height = AppDimensions.chipHeight,
    this.trailingText,
    this.background,
    this.foreground,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final AppIcons? icon;
  final bool removable;
  final int? count;
  final double height;

  /// Small numeric suffix ("−10% 7 600").
  final String? trailingText;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final bg = background ?? (selected ? c.selected : c.surface);
    final fg = foreground ?? (selected ? c.onSelected : c.textPrimary);
    return Semantics(
      button: true,
      selected: selected,
      label: removable ? '$label, remove' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadius.pillAll,
            border: selected || background != null ? null : Border.all(color: c.line2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[AppIcon(icon!, size: 16, color: fg), const SizedBox(width: 6)],
            Text(label, style: t.chip.copyWith(color: fg)),
            if (trailingText != null) ...[
              const SizedBox(width: 5),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(trailingText!, style: t.numOf(t.caption.copyWith(color: fg))),
              ),
            ],
            if (count != null) ...[
              const SizedBox(width: 5),
              Text('$count', style: t.numOf(t.label.copyWith(fontSize: 10.5, color: fg.withValues(alpha: .6)), weight: FontWeight.w800)),
            ],
            if (removable) ...[const SizedBox(width: 6), AppIcon(AppIcons.close, size: 14, color: fg.withValues(alpha: .6))],
          ]),
        ),
      ),
    );
  }
}

/// Horizontally scrolling row of chips with the screen gutter.
class ChipScroller extends StatelessWidget {
  const ChipScroller({super.key, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.screen, vertical: 2)});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: AppSpacing.sm), children[i]],
      ]),
    );
  }
}

/// Wrapping group of chips.
class ChipWrap extends StatelessWidget {
  const ChipWrap({super.key, required this.children, this.alignment = WrapAlignment.start});
  final List<Widget> children;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, alignment: alignment, children: children);
}
