import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../layout/pressable.dart';
import '../../../core/utils/bidi_text.dart';

/// Specification table: label … value lines in a rounded block.
class SpecList extends StatelessWidget {
  const SpecList({super.key, required this.rows});

  /// (label, value) pairs; value may be a widget.
  final List<(Widget, Widget)> rows;

  /// Convenience for plain text rows.
  factory SpecList.text(BuildContext context, List<(String, String)> rows) {
    final t = context.text;
    return SpecList(rows: [
      for (final (k, v) in rows)
        (
          Text(k, style: t.small.copyWith(fontSize: 13, color: context.colors.textTertiary)),
          Text(v, style: t.small.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: context.colors.textPrimary), textAlign: TextAlign.end),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: c.line)),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(border: i == rows.length - 1 ? null : Border(bottom: BorderSide(color: c.line))),
            // The label keeps its natural width (up to 62%); the value takes the rest.
            child: LayoutBuilder(
              builder: (context, box) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .62), child: rows[i].$1),
                const SizedBox(width: 16),
                Expanded(child: Align(alignment: AlignmentDirectional.centerEnd, child: rows[i].$2)),
              ]),
            ),
          ),
      ]),
    );
  }
}

/// Three equal stat tiles ("9 verified handovers · 4.8 · 96%").
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.items});

  /// (value, caption) — the caption may be a widget (stars).
  final List<(String, Widget)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Directionality(textDirection: TextDirection.ltr, child: Text(items[i].$1, style: t.statValue)),
              const SizedBox(height: 6),
              DefaultTextStyle(style: t.caption, child: items[i].$2),
            ]),
          ),
        ),
      ],
    ]);
  }
}

/// List row: optional leading icon tile, title, subtitle, trailing (chevron by default).
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.leadingIcon,
    this.trailing,
    this.showChevron = false,
    this.onTap,
    this.titleStyle,
    this.dense = false,
    this.destructive = false,
    this.semanticLabel,
    this.divider = true,
    this.subtitleDirection,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final AppIcons? leadingIcon;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback? onTap;
  final TextStyle? titleStyle;
  final bool dense;
  final bool destructive;
  final String? semanticLabel;
  final bool divider;

  /// The subtitle's own direction when it is written in a known language
  /// that may differ from the app's (a language's sample sentence).
  final TextDirection? subtitleDirection;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final color = destructive ? c.error : null;
    final row = Container(
      constraints: BoxConstraints(minHeight: dense ? 44 : 58),
      padding: EdgeInsets.symmetric(horizontal: 2, vertical: dense ? 10 : 13),
      decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: c.line)) : null),
      child: Row(children: [
        if (leadingIcon != null) ...[
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.line)),
            child: AppIcon(leadingIcon!, size: 20, color: color ?? c.textPrimary),
          ),
          const SizedBox(width: 14),
        ],
        if (leading != null) ...[leading!, const SizedBox(width: 14)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: (titleStyle ?? t.listTitle).copyWith(color: color)),
            if (subtitle != null && subtitle!.isNotEmpty) ...[const SizedBox(height: 2), subtitleDirection == null ? Text(subtitle!, style: t.listSubtitle) : ContentText(subtitle!, style: t.listSubtitle, direction: subtitleDirection)],
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        if (showChevron) ...[const SizedBox(width: 8), AppIcon(AppIcons.forward, size: 18, color: c.textDisabled)],
      ]),
    );
    if (onTap == null) return Semantics(label: semanticLabel, child: row);
    return Pressable(onTap: onTap, semanticLabel: semanticLabel ?? title, scale: .99, child: row);
  }
}
