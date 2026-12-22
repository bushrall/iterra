import 'package:material_ui/material_ui.dart';

import '../../core/icons/app_icons.dart';
import '../../shared/widgets/layout/pressable.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';
import 'ed_buttons.dart';
import 'ed_layout.dart';
import 'ed_text.dart';

/// Frame of the secondary editorial pages (settings, deals, handover,
/// account): a back control, an optional small centred title and trailing
/// controls, an oversized headline with a kicker and a lead paragraph, then
/// the page's own content in the editorial gutter.
class EdPage extends StatelessWidget {
  const EdPage({
    super.key,
    required this.children,
    this.topTitle,
    this.kicker,
    this.headline,
    this.body,
    this.trailing = const [],
    this.leading,
    this.bottomBar,
    this.showBack = true,
    this.onBack,
    this.headlineStyle,
    this.before = const [],
    this.hasNav = false,
    this.padChildren = true,
    this.liveHeadline = false,
  });

  final List<Widget> children;

  /// Small centred title of the top bar.
  final String? topTitle;

  /// Small uppercase label above the headline.
  final String? kicker;

  /// Oversized headline; `*accent*` phrases are set light and faded.
  final String? headline;
  final String? body;
  final List<Widget> trailing;
  final Widget? leading;
  final Widget? bottomBar;
  final bool showBack;
  final VoidCallback? onBack;
  final TextStyle? headlineStyle;

  /// Slivers placed between the top bar and the headline (offline strip).
  final List<Widget> before;
  final bool hasNav;

  /// Wrap [children] in the gutter (false for full-bleed content).
  final bool padChildren;

  /// Announce the headline when it changes (state pages).
  final bool liveHeadline;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final showBar = showBack || leading != null || trailing.isNotEmpty || topTitle != null;
    return EdScaffold(
      hasNav: hasNav,
      bottomBar: bottomBar,
      slivers: [
        if (showBar)
          SliverToBoxAdapter(
            child: EdTopBar(
              leading: leading ?? (showBack ? EdBackButton(onPressed: onBack) : null),
              title: topTitle,
              trailing: trailing,
            ),
          ),
        ...before,
        if (kicker != null || headline != null || body != null)
          SliverToBoxAdapter(
            child: EdEntrance(
              child: EdPageHeader(kicker: kicker, headline: headline, body: body, style: headlineStyle ?? ed.t.display, live: liveHeadline),
            ),
          ),
        if (padChildren)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            sliver: SliverList.list(children: children),
          )
        else
          SliverList.list(children: children),
      ],
    );
  }
}

/// Kicker, oversized headline and lead paragraph of an editorial page.
class EdPageHeader extends StatelessWidget {
  const EdPageHeader({super.key, this.kicker, this.headline, this.body, this.style, this.live = false, this.center = false, this.padding});

  final String? kicker;
  final String? headline;
  final String? body;
  final TextStyle? style;
  final bool live;
  final bool center;
  final EdgeInsetsGeometry? padding;

  /// [style], smaller when the longest word is wider than the page (a small
  /// phone, large text), so that no word is cut in the middle.
  static TextStyle _fitted(BuildContext context, String text, TextStyle style, double width) {
    var widest = 0.0;
    for (final word in edPlain(text).split(RegExp(r'\s+'))) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    if (widest <= width || widest == 0) return style;
    final shrink = width / widest * .98;
    return style.copyWith(fontSize: style.fontSize! * shrink, letterSpacing: (style.letterSpacing ?? 0) * shrink);
  }

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final align = center ? TextAlign.center : TextAlign.start;
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, EdSpace.xl),
      child: Column(crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
        if (kicker != null) ...[EdLabel(kicker!, color: ed.c.ink3), const SizedBox(height: EdSpace.md)],
        if (headline != null)
          Semantics(
            header: true,
            liveRegion: live,
            child: LayoutBuilder(
              builder: (context, box) => EdAccentText(headline!, style: _fitted(context, headline!, style ?? ed.t.display, box.maxWidth), textAlign: align),
            ),
          ),
        if (body != null) ...[
          const SizedBox(height: EdSpace.md),
          Text(body!, style: ed.t.body, textAlign: align),
        ],
      ]),
    );
  }
}

/// A plain editorial row: optional leading, title over a quiet subtitle,
/// a trailing control or a chevron, a hairline under it. Tapping the row
/// does what its trailing control does.
class EdRow extends StatelessWidget {
  const EdRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.chevron = false,
    this.onTap,
    this.divider = true,
    this.danger = false,
    this.semanticLabel,
    this.titleStyle,
    this.subtitleDirection,
    this.selected,
    this.index,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool chevron;
  final VoidCallback? onTap;
  final bool divider;
  final bool danger;
  final String? semanticLabel;
  final TextStyle? titleStyle;
  final TextDirection? subtitleDirection;
  final bool? selected;

  /// Two-digit index shown before the title ("01").
  final String? index;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final c = ed.c;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: c.line)) : null),
      child: Row(children: [
        if (index != null) SizedBox(width: 34, child: Text(index!, style: ed.t.index)),
        if (leading != null) ...[leading!, const SizedBox(width: 14)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: (titleStyle ?? ed.t.lead.copyWith(fontSize: 16, fontWeight: FontWeight.w500)).copyWith(color: danger ? c.error : null)),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: ed.t.small.copyWith(color: c.ink3), textDirection: subtitleDirection == Directionality.of(context) ? null : subtitleDirection),
            ],
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        if (chevron) ...[const SizedBox(width: 8), AppIcon(AppIcons.forward, size: 16, color: c.ink3)],
      ]),
    );
    if (onTap == null) return Semantics(container: true, child: row);
    return Pressable(onTap: onTap, scale: .99, selected: selected, semanticLabel: semanticLabel ?? (subtitle == null ? title : '$title, $subtitle'), child: ExcludeSemantics(child: row));
  }
}

/// The colour of an [EdNotice].
enum EdTone {
  info(EdPalette.powder),
  warning(EdPalette.butter),
  danger(EdPalette.blush),
  success(Color(0xFFC9E3CC)),
  accent(EdPalette.lilac);

  const EdTone(this.color);
  final Color color;
}

/// A pastel block with a short message (replaces the original banners):
/// icon, title, body and optional actions.
class EdNotice extends StatelessWidget {
  const EdNotice({super.key, required this.title, this.body, this.icon, this.tone = EdTone.info, this.actions = const [], this.onTap});

  final String title;
  final String? body;
  final AppIcons? icon;
  final EdTone tone;
  final List<Widget> actions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    const ink = EdPalette.ink;
    final dark = ed.c.isDark;
    final bg = dark ? tone.color.withValues(alpha: .22) : tone.color;
    final fg = dark ? ed.c.ink : ink;
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(EdRadius.image)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) ...[Padding(padding: const EdgeInsets.only(top: 1), child: AppIcon(icon!, size: 18, color: fg)), const SizedBox(width: 12)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ed.t.lead.copyWith(fontSize: 15.5, fontWeight: FontWeight.w500, color: fg)),
            if (body != null) ...[const SizedBox(height: 4), Text(body!, style: ed.t.small.copyWith(color: fg.withValues(alpha: .78)))],
            if (actions.isNotEmpty) ...[const SizedBox(height: 6), Wrap(spacing: 4, children: actions)],
          ]),
        ),
        if (onTap != null) ...[const SizedBox(width: 8), AppIcon(AppIcons.arrowUpRight, size: 16, color: fg)],
      ]),
    );
    if (onTap == null) return Semantics(container: true, liveRegion: true, child: box);
    return Pressable(onTap: onTap, scale: .985, semanticLabel: body == null ? title : '$title. $body', child: box);
  }
}

/// A two-column table of facts (label · value) with hairlines.
class EdSpecTable extends StatelessWidget {
  const EdSpecTable({super.key, required this.rows});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Column(children: [
      for (final (label, value) in rows)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 2, child: Text(ed.upper(label), style: ed.t.label.copyWith(color: ed.c.ink3))),
            Expanded(flex: 3, child: Text(value, style: ed.t.body.copyWith(color: ed.c.ink))),
          ]),
        ),
    ]);
  }
}

/// Numbered steps ("01 Check the item…").
class EdSteps extends StatelessWidget {
  const EdSteps({super.key, required this.steps, this.done = false});
  final List<String> steps;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 40, child: Text(edIndex(i + 1), style: ed.t.priceLarge.copyWith(fontSize: 22, color: ed.c.ink3))),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 3), child: Text(steps[i], style: ed.t.lead.copyWith(fontSize: 16)))),
            if (done) Padding(padding: const EdgeInsets.only(top: 4), child: AppIcon(AppIcons.check, size: 16, color: ed.c.ink)),
          ]),
        ),
    ]);
  }
}

/// Section label inside a page: small uppercase words with an index.
class EdSectionLabel extends StatelessWidget {
  const EdSectionLabel(this.text, {super.key, this.index, this.top = EdSpace.xxl});
  final String text;
  final String? index;
  final double top;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: EdSpace.sm),
      child: Row(children: [
        if (index != null) SizedBox(width: 34, child: Text(index!, style: ed.t.index)),
        Expanded(child: Semantics(header: true, child: Text(ed.upper(text), style: ed.t.label.copyWith(fontSize: 11.5)))),
      ]),
    );
  }
}

/// Large pastel disc with an icon: the figure of state pages.
class EdFigure extends StatelessWidget {
  const EdFigure({super.key, required this.icon, this.color = EdPalette.lilac, this.size = 120});
  final AppIcons icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = context.ed.c.isDark;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: dark ? color.withValues(alpha: .25) : color, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: AppIcon(icon, size: size * .32, color: dark ? context.ed.c.ink : EdPalette.ink),
      ),
    );
  }
}

/// Vertical stack of full-width buttons with the editorial spacing.
class EdActions extends StatelessWidget {
  const EdActions({super.key, required this.children, this.top = EdSpace.xl});
  final List<Widget> children;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: EdSpace.sm), children[i]],
        ]),
      );
}
