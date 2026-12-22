import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Rounded search bar. As a button it opens search; with [controller] it is
/// a live text input. [onFilter] adds the round filter key at the end.
class SearchPill extends StatelessWidget {
  const SearchPill({
    super.key,
    required this.placeholder,
    this.onTap,
    this.onFilter,
    this.filterLabel,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.height = AppDimensions.searchHeight,
    this.value,
  });

  final String placeholder;
  final VoidCallback? onTap;
  final VoidCallback? onFilter;
  final String? filterLabel;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final double height;

  /// Shown instead of the placeholder when used as a button (current query).
  final String? value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final hintStyle = t.small.copyWith(fontSize: 13.5, color: c.textTertiary);
    final field = controller != null
        ? TextField(
            controller: controller,
            autofocus: autofocus,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            textInputAction: TextInputAction.search,
            style: t.input,
            decoration: InputDecoration(
              isCollapsed: true,
              border: InputBorder.none,
              hintText: placeholder,
              hintStyle: hintStyle.copyWith(color: c.textDisabled),
            ),
          )
        : Text(value ?? placeholder,
            style: value != null ? hintStyle.copyWith(color: c.textPrimary) : hintStyle, maxLines: 1, overflow: TextOverflow.ellipsis);
    final bar = Container(
      height: height,
      padding: EdgeInsetsDirectional.only(start: 16, end: onFilter != null ? 5 : 16),
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.pillAll, border: Border.all(color: c.line2)),
      child: Row(children: [
        AppIcon(AppIcons.search, size: 18, color: c.textTertiary),
        const SizedBox(width: 10),
        Expanded(child: field),
        if (onFilter != null)
          Semantics(
            button: true,
            label: filterLabel,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onFilter,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.selected, shape: BoxShape.circle),
                child: AppIcon(AppIcons.filter, size: 18, color: c.onSelected),
              ),
            ),
          ),
      ]),
    );
    if (controller != null || onTap == null) return bar;
    return Semantics(
      button: true,
      label: value ?? placeholder,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: bar),
    );
  }
}
