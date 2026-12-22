import 'package:material_ui/material_ui.dart';

import '../../core/icons/app_icons.dart';
import '../../shared/widgets/layout/pressable.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';

/// Text whose `*starred*` phrases are set light and faded, the editorial
/// counterpart of the original serif accent ("Featured *this week*").
class EdAccentText extends StatelessWidget {
  const EdAccentText(this.text, {super.key, required this.style, this.accentColor, this.textAlign, this.maxLines});

  final String text;
  final TextStyle style;
  final Color? accentColor;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final accent = style.copyWith(fontWeight: FontWeight.w300, color: accentColor ?? context.ed.c.ink3);
    final parts = text.split('*');
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++)
          if (parts[i].isNotEmpty) TextSpan(text: parts[i], style: i.isOdd ? accent : null),
      ]),
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

/// Removes the `*accent*` markers from a localized string.
String edPlain(String s) => s.replaceAll('*', '');

/// Small uppercase label ("SEARCH", "ALERTS 03").
class EdLabel extends StatelessWidget {
  const EdLabel(this.text, {super.key, this.color, this.style});
  final String text;
  final Color? color;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Text(ed.upper(text), style: (style ?? ed.t.label).copyWith(color: color), maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}

/// A tappable uppercase label: the minimal top navigation of the
/// references ("SEARCH" · "BAG 09"). At least 44 px tall for touch.
class EdLabelButton extends StatelessWidget {
  const EdLabelButton({super.key, required this.label, required this.onTap, this.icon, this.trailingIcon, this.color, this.semanticLabel, this.underline = false});

  final String label;
  final VoidCallback? onTap;
  final AppIcons? icon;
  final AppIcons? trailingIcon;
  final Color? color;
  final String? semanticLabel;
  final bool underline;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final fg = color ?? ed.c.ink;
    return Pressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: semanticLabel ?? label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[AppIcon(icon!, size: 14, color: fg), const SizedBox(width: 6)],
          ExcludeSemantics(
            child: Text(
              ed.upper(label),
              style: ed.t.label.copyWith(color: fg, decoration: underline ? TextDecoration.underline : null, decorationColor: fg),
            ),
          ),
          if (trailingIcon != null) ...[const SizedBox(width: 4), AppIcon(trailingIcon!, size: 13, color: fg)],
        ]),
      ),
    );
  }
}

/// SSENSE-style section header: tabular index, uppercase title, chevron.
///
///     007   NEW FROM                                   >
class EdIndexHeader extends StatelessWidget {
  const EdIndexHeader({super.key, required this.index, required this.title, this.onTap, this.actionLabel, this.padding});

  final String index;
  final String title;
  final VoidCallback? onTap;

  /// Shown instead of the chevron ("CLEAR", "WHY THESE").
  final String? actionLabel;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final row = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      SizedBox(width: 34, child: Text(index, style: ed.t.index)),
      Expanded(child: Semantics(header: true, child: Text(ed.upper(edPlain(title)), style: ed.t.label.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis))),
      if (actionLabel != null)
        EdLabelButton(label: actionLabel!, onTap: onTap, color: ed.c.ink3)
      else if (onTap != null)
        ExcludeSemantics(child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon(AppIcons.forward, size: 16, color: ed.c.ink)))),
    ]);
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.section, EdSpace.gutter - 8, EdSpace.sm),
      child: onTap != null && actionLabel == null ? Pressable(onTap: onTap, semanticLabel: edPlain(title), child: row) : row,
    );
  }
}

/// Two-digit index ("01", "12").
String edIndex(int i, [int width = 2]) => i.toString().padLeft(width, '0');

/// Oversized multi-line headline. Each `\n` line is shrunk (never grown) to
/// fit the width, so 72 pt words never overflow in any language; `*accent*`
/// phrases are set light and faded.
class EdMegaLines extends StatelessWidget {
  const EdMegaLines(this.text, {super.key, required this.style, this.accentColor, this.alignment = AlignmentDirectional.centerStart, this.semanticsLabel});

  final String text;
  final TextStyle style;
  final Color? accentColor;
  final AlignmentGeometry alignment;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    // Track which lines sit inside an accent run that spans line breaks.
    var inAccent = false;
    final lines = <Widget>[];
    for (final raw in text.split('\n')) {
      final line = inAccent ? '*$raw' : raw;
      final stars = '*'.allMatches(raw).length;
      if (stars.isOdd) inAccent = !inAccent;
      lines.add(SizedBox(
        width: double.infinity,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: EdAccentText(line, style: style, accentColor: accentColor),
        ),
      ));
    }
    return Semantics(
      header: true,
      label: semanticsLabel ?? edPlain(text).replaceAll('\n', ' '),
      excludeSemantics: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: lines),
    );
  }
}
