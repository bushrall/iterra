import 'package:material_ui/material_ui.dart';
import '../../../app/theme/app_colors.dart';

import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/theme_context.dart';

/// A tab of [SegmentedTabs].
class SegmentTab<T> {
  const SegmentTab(this.value, this.label, {this.count});
  final T value;
  final String label;
  final int? count;
}

/// Pill segmented control ("Buying 3 · Selling 3 · Offers 2").
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({super.key, required this.tabs, required this.selected, required this.onChanged, this.margin = const EdgeInsets.symmetric(horizontal: AppSpacing.screen)});

  final List<SegmentTab<T>> tabs;
  final T selected;
  final ValueChanged<T> onChanged;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.surface3, borderRadius: AppRadius.pillAll),
      child: Row(children: [
        for (final tab in tabs)
          Expanded(
            child: Semantics(
              selected: tab.value == selected,
              button: true,
              label: tab.count == null ? tab.label : '${tab.label}, ${tab.count}',
              excludeSemantics: true,
              onTap: () => onChanged(tab.value),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(tab.value),
                child: AnimatedContainer(
                  duration: AppMotion.of(context, AppMotion.fast),
                  padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                  decoration: BoxDecoration(
                    color: tab.value == selected ? c.tabSelected : Colors.transparent,
                    borderRadius: AppRadius.pillAll,
                    boxShadow: tab.value == selected && !c.isDark
                        ? const [BoxShadow(color: AppOverlays.tabShadow, blurRadius: 3, offset: Offset(0, 1))]
                        : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(tab.label,
                          style: t.chip.copyWith(
                              fontWeight: FontWeight.w700, color: tab.value == selected ? c.tabSelectedText : c.textTertiary)),
                      if (tab.count != null) ...[
                        const SizedBox(width: 4),
                        Text('${tab.count}',
                            style: t.numOf(t.label, weight: FontWeight.w800)
                                .copyWith(color: tab.value == selected ? c.tabSelectedText : c.textTertiary)),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
