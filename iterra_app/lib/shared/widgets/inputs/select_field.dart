import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Dropdown-style field that opens a picker (usually a bottom sheet).
class SelectField extends StatelessWidget {
  const SelectField({super.key, required this.value, required this.onTap, this.icon, this.semanticLabel});
  final String value;
  final VoidCallback onTap;
  final AppIcons? icon;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: semanticLabel == null ? value : '$semanticLabel: $value',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: AppDimensions.inputHeight,
          padding: const EdgeInsetsDirectional.only(start: 14, end: 12),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(AppRadius.input), border: Border.all(color: c.line2)),
          child: Row(children: [
            if (icon != null) ...[AppIcon(icon!, size: 18, color: c.textTertiary), const SizedBox(width: 10)],
            Expanded(child: Text(value, style: context.text.input)),
            AppIcon(AppIcons.chevronDown, size: 18, color: c.textTertiary),
          ]),
        ),
      ),
    );
  }
}
