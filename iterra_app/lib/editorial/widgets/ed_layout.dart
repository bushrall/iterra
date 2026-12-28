import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/icons/app_icons.dart';
import '../../shared/widgets/layout/pressable.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';
import 'ed_buttons.dart';
import 'ed_text.dart';

/// Page frame of the editorial screens: the off-white / black ground, one
/// smooth scroll of slivers, room for the floating navigation, an optional
/// bottom action bar and pull to refresh.
///
/// The page scrolls edge to edge, so a band in the ground colour covers the
/// status bar: content scrolling up passes underneath it instead of showing
/// behind the clock and icons. With [topSafeArea] the band is always there;
/// pages that start with a full-bleed photo ([topSafeArea] false) pass
/// [statusBarScrimAfter], the scroll offset at which the band fades in.
class EdScaffold extends StatefulWidget {
  const EdScaffold({
    super.key,
    required this.slivers,
    this.hasNav = false,
    this.bottomBar,
    this.onRefresh,
    this.topSafeArea = true,
    this.controller,
    this.overlay,
    this.statusBarScrimAfter,
  });

  final List<Widget> slivers;
  final bool hasNav;
  final Widget? bottomBar;
  final Future<void> Function()? onRefresh;
  final bool topSafeArea;
  final ScrollController? controller;

  /// Floating layer above the scroll (top controls over a photo).
  final Widget? overlay;

  /// Scroll offset after which the status-bar band shows on a page without
  /// [topSafeArea]. Null: the band always shows with [topSafeArea], never
  /// without it.
  final double? statusBarScrimAfter;

  @override
  State<EdScaffold> createState() => _EdScaffoldState();
}

class _EdScaffoldState extends State<EdScaffold> {
  /// Vertical offset of the page's own scroll view.
  final _offset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) _offset.value = n.metrics.pixels;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final c = context.ed.c;
    final inset = MediaQuery.paddingOf(context);
    final clearance = w.hasNav ? EdSpace.navClearance + inset.bottom * .5 : (w.bottomBar == null ? 32 + inset.bottom : 24.0);
    Widget scroll = CustomScrollView(
      controller: w.controller,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        if (w.topSafeArea) SliverToBoxAdapter(child: SizedBox(height: inset.top)),
        ...w.slivers,
        SliverToBoxAdapter(child: SizedBox(height: clearance)),
      ],
    );
    if (w.onRefresh != null) {
      scroll = RefreshIndicator(onRefresh: w.onRefresh!, color: c.ink, backgroundColor: c.surface, child: scroll);
    }
    final after = w.statusBarScrimAfter;
    final scrim = inset.top <= 0 || (!w.topSafeArea && after == null)
        ? null
        : Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: inset.top,
            child: IgnorePointer(
              child: w.topSafeArea
                  ? ColoredBox(color: c.ground)
                  : ValueListenableBuilder<double>(
                      valueListenable: _offset,
                      builder: (_, offset, _) => AnimatedOpacity(
                        opacity: offset >= after! ? 1 : 0,
                        duration: const Duration(milliseconds: 160),
                        child: ColoredBox(color: c.ground),
                      ),
                    ),
            ),
          );
    final layers = <Widget>[
      Positioned.fill(child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: scroll)),
      ?w.overlay,
      ?scrim,
    ];
    return Scaffold(
      backgroundColor: c.ground,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.maxContentWidth),
          child: Column(children: [
            Expanded(child: Stack(children: layers)),
            ?w.bottomBar,
          ]),
        ),
      ),
    );
  }
}

/// Minimal top bar: a leading control, a small centred title, trailing
/// controls. Not a Material app bar: it scrolls with the page.
class EdTopBar extends StatelessWidget {
  const EdTopBar({super.key, this.leading, this.title, this.trailing = const [], this.padding});

  final Widget? leading;
  final String? title;
  final List<Widget> trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(EdSpace.gutter - 6, EdSpace.sm, EdSpace.gutter - 6, 0),
      child: SizedBox(
        height: 52,
        child: Stack(alignment: Alignment.center, children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 96),
              child: Semantics(header: true, child: Text(title!, style: ed.t.lead.copyWith(fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ),
          Row(children: [
            ?leading,
            const Spacer(),
            ...trailing,
          ]),
        ]),
      ),
    );
  }
}

/// Fades and lifts its child in once, when first shown. Lightweight: one
/// controller, no rebuilds of the child. Off when motion is reduced.
class EdEntrance extends StatefulWidget {
  const EdEntrance({super.key, required this.child, this.delay = 0, this.offset = 18});
  final Widget child;

  /// Staggering step (each step is 60 ms).
  final int delay;
  final double offset;

  @override
  State<EdEntrance> createState() => _EdEntranceState();
}

class _EdEntranceState extends State<EdEntrance> with SingleTickerProviderStateMixin {
  late final int _delayMs = 60 * widget.delay;
  late final AnimationController _c = AnimationController(vsync: this, duration: EdMotion.entrance + Duration(milliseconds: _delayMs));
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Interval(_delayMs / (_delayMs + EdMotion.entrance.inMilliseconds), 1, curve: EdMotion.emphasized),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Stagger through the curve's interval, not a timer.
    if (EdMotion.of(context, EdMotion.entrance) == Duration.zero) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (context, child) => Opacity(
          opacity: _a.value,
          child: Transform.translate(offset: Offset(0, (1 - _a.value) * widget.offset), child: child),
        ),
        child: widget.child,
      );
}

/// Bottom action bar of pushed screens (product, sell form).
class EdBottomBar extends StatelessWidget {
  const EdBottomBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.ed.c;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.ground, border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(EdSpace.gutter - 4, 10, EdSpace.gutter - 4, 10),
          child: Row(children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(width: EdSpace.sm),
              children[i],
            ],
          ]),
        ),
      ),
    );
  }
}

/// Category / tab chip with a superscript count ("Favourites ¹²").
class EdChip extends StatelessWidget {
  const EdChip({super.key, required this.label, this.count, this.selected = false, this.onTap, this.removable = false, this.icon, this.crossed = false, this.semanticLabel});

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback? onTap;
  final bool removable;
  final AppIcons? icon;

  /// Struck through: it exists but cannot be chosen.
  final bool crossed;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final c = ed.c;
    final fg = selected ? c.onInverse : c.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      scale: .95,
      semanticLabel: semanticLabel ?? (count == null ? label : '$label, $count'),
      child: AnimatedContainer(
        duration: EdMotion.of(context, EdMotion.fast),
        curve: EdMotion.ease,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected ? c.inverse : c.surface,
          borderRadius: BorderRadius.circular(EdRadius.pill),
          border: Border.all(color: selected ? c.inverse : c.line),
        ),
        child: ExcludeSemantics(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[AppIcon(icon!, size: 14, color: fg), const SizedBox(width: 6)],
            Text(label, style: ed.t.small.copyWith(color: fg, fontWeight: FontWeight.w500, decoration: crossed ? TextDecoration.lineThrough : null)),
            if (count != null)
              Transform.translate(
                offset: const Offset(0, -5),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 3),
                  child: Text('$count', style: ed.t.index.copyWith(color: fg.withValues(alpha: .6), fontSize: 9)),
                ),
              ),
            if (removable) ...[const SizedBox(width: 6), AppIcon(AppIcons.close, size: 12, color: fg)],
          ]),
        ),
      ),
    );
  }
}

/// A horizontally scrolling row of [EdChip]s, flush with the gutter.
class EdChipRow extends StatelessWidget {
  const EdChipRow({super.key, required this.children, this.padding});
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: padding ?? const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (_, i) => Center(child: children[i]),
        ),
      );
}

/// Empty / zero state: a big faded word, a line of explanation, actions.
class EdEmptyState extends StatelessWidget {
  const EdEmptyState({super.key, required this.title, required this.body, this.actions = const [], this.kicker});
  final String title;
  final String body;
  final String? kicker;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xxl, EdSpace.gutter, EdSpace.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (kicker != null) ...[EdLabel(kicker!, color: ed.c.ink3), const SizedBox(height: EdSpace.md)],
        Semantics(header: true, child: EdAccentText(title, style: ed.t.headline)),
        const SizedBox(height: EdSpace.md),
        Text(body, style: ed.t.body),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: EdSpace.xl),
          Wrap(spacing: EdSpace.sm, runSpacing: EdSpace.sm, children: actions),
        ],
      ]),
    );
  }
}

/// Hairline divider in the editorial gutter.
class EdRule extends StatelessWidget {
  const EdRule({super.key, this.indent = EdSpace.gutter});
  final double indent;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(horizontal: indent),
        child: Divider(height: 1, thickness: 1, color: context.ed.c.line),
      );
}

/// Re-export for screens that only need the circle buttons.
typedef EdIconButton = EdCircleButton;
