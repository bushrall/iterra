import 'package:material_ui/material_ui.dart';
import '../../../app/theme/app_colors.dart';

import '../../../app/theme/app_motion.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Pill switch (50×30).
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged, required this.semanticLabel, this.dimmed = false});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String semanticLabel;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = AppMotion.of(context, AppMotion.medium);
    return Semantics(
      toggled: value,
      label: semanticLabel,
      enabled: onChanged != null,
      excludeSemantics: true,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Opacity(
          opacity: dimmed ? .5 : 1,
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.fast),
            width: 50,
            height: 30,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: value ? c.selected : c.surface3, borderRadius: BorderRadius.circular(999)),
            child: AnimatedAlign(
              duration: d,
              curve: AppMotion.ease,
              alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: value ? c.switchKnobOn : c.switchKnob,
                  shape: BoxShape.circle,
                  boxShadow: const [BoxShadow(color: AppOverlays.knobShadow, blurRadius: 5, offset: Offset(0, 2))],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round radio indicator (22 px). Use inside a tappable row.
class AppRadio extends StatelessWidget {
  const AppRadio({super.key, required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? c.selected : Colors.transparent,
        border: selected ? null : Border.all(color: c.line3, width: 1.5),
      ),
      child: selected ? Container(width: 8, height: 8, decoration: BoxDecoration(color: c.onSelected, shape: BoxShape.circle)) : null,
    );
  }
}

/// Rounded-square checkbox (22 px).
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({super.key, required this.value, required this.onChanged, required this.semanticLabel});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      checked: value,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: () => onChanged(!value),
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: value ? c.selected : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            border: value ? null : Border.all(color: c.line3, width: 1.5),
          ),
          child: value ? AppIcon(AppIcons.check, size: 14, color: c.onSelected) : null,
        ),
      ),
    );
  }
}
