import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../buttons/app_icon_button.dart';

/// Back button that pops the route (or goes home when there is nothing to pop).
class AppBackButton extends StatelessWidget {
  const AppBackButton({super.key, this.style = AppIconButtonStyle.surface, this.icon = AppIcons.back, this.onPressed});
  final AppIconButtonStyle style;
  final AppIcons icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppIconButton(
        icon: icon,
        style: style,
        semanticLabel: icon == AppIcons.close ? context.strings.close : context.strings.back,
        onPressed: onPressed ?? () => context.canPop() ? context.pop() : context.go('/home'),
      );
}

/// Top bar: back button, optional title (with `*accent*`), trailing actions.
/// Sliver version stays pinned with a frosted background.
class AppTopBar extends StatelessWidget {
  const AppTopBar({super.key, this.title, this.subtitle, this.actions = const [], this.showBack = true, this.onBack, this.titleWidget});

  final String? title;

  /// Replaces the title text (e.g. a search pill on results).
  final Widget? titleWidget;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    return Container(
      constraints: const BoxConstraints(minHeight: AppDimensions.topBarHeight),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(children: [
        if (showBack) ...[AppBackButton(onPressed: onBack), const SizedBox(width: 10)],
        Expanded(
          child: titleWidget ?? (title == null
              ? const SizedBox.shrink()
              : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Semantics(header: true, child: Text(title!, style: t.title1.copyWith(fontSize: 20), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle!, style: t.meta)],
                ])),
        ),
        for (final a in actions) ...[const SizedBox(width: 8), a],
      ]),
    );
  }
}

/// Pinned, frosted version of [AppTopBar] for [CustomScrollView]s.
class SliverAppTopBar extends StatelessWidget {
  const SliverAppTopBar({super.key, this.title, this.subtitle, this.actions = const [], this.showBack = true, this.onBack, this.titleWidget});

  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBack;
  final VoidCallback? onBack;
  final Widget? titleWidget;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _BarDelegate(
        height: AppDimensions.topBarHeight + 12 + top + (subtitle != null ? 16 : 0),
        top: top,
        child: AppTopBar(title: title, titleWidget: titleWidget, subtitle: subtitle, actions: actions, showBack: showBack, onBack: onBack),
      ),
    );
  }
}

class _BarDelegate extends SliverPersistentHeaderDelegate {
  _BarDelegate({required this.height, required this.top, required this.child});
  final double height;
  final double top;
  final Widget child;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final c = context.colors;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: shrinkOffset > 0 || overlapsContent ? 16 : 0, sigmaY: shrinkOffset > 0 || overlapsContent ? 16 : 0),
        child: Container(
          color: c.background.withValues(alpha: .86),
          padding: EdgeInsets.only(top: top),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_BarDelegate old) => old.child != child || old.height != height;
}
