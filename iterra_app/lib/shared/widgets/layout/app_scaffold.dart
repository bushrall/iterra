import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/theme_context.dart';
import 'content_width.dart';

/// Base page: themed background, centred phone-width content, optional
/// sticky bottom bar, and bottom clearance for the dock on tab screens.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.slivers,
    this.bottomBar,
    this.hasDock = false,
    this.background,
    this.controller,
    this.onRefresh,
    this.topSafeArea = true,
  });

  final List<Widget> slivers;
  final Widget? bottomBar;
  final bool hasDock;
  final Color? background;
  final ScrollController? controller;
  final Future<void> Function()? onRefresh;

  /// Adds the status-bar inset when the first sliver is not a top bar.
  final bool topSafeArea;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final clearance = hasDock ? AppDimensions.dockClearance + bottomInset * .5 : (bottomBar == null ? 24 + bottomInset : 24.0);
    Widget scroll = CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        if (topSafeArea) SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).top)),
        ...slivers,
        SliverToBoxAdapter(child: SizedBox(height: clearance)),
      ],
    );
    if (onRefresh != null) {
      scroll = RefreshIndicator(onRefresh: onRefresh!, color: context.colors.primary, backgroundColor: context.colors.surface, child: scroll);
    }
    return Scaffold(
      backgroundColor: background ?? context.colors.background,
      body: ContentWidth(
        child: Column(children: [
          Expanded(child: scroll),
          ?bottomBar,
        ]),
      ),
    );
  }
}

/// Horizontal screen gutter as a sliver.
class SliverPad extends StatelessWidget {
  const SliverPad({super.key, required this.child, this.top = 0, this.horizontal = 18});
  final Widget child;
  final double top;
  final double horizontal;

  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: EdgeInsets.fromLTRB(horizontal, top, horizontal, 0),
        sliver: SliverToBoxAdapter(child: child),
      );
}
