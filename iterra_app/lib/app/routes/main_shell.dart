import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_dimensions.dart';
import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../shared/widgets/navigation/dock_navigation_bar.dart';

/// Hosts the five dock tabs. Each tab keeps its own navigation stack and
/// scroll position ([StatefulShellRoute.indexedStack]).
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final unread = context.select<ConversationsController, int>((c) => c.unreadTotal);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(children: [
        Positioned.fill(child: shell),
        Positioned(
          left: 0,
          right: 0,
          bottom: (bottom > 0 ? bottom - 10 : 0) + AppDimensions.dockBottomGap,
          child: Center(
            child: DockNavigationBar(
              currentIndex: shell.currentIndex,
              onSelect: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
              items: [
                DockItem(icon: AppIcons.home, label: s.navHome),
                DockItem(icon: AppIcons.heart, label: s.navSaved),
                DockItem(icon: AppIcons.plus, label: s.navSell, isSellKey: true),
                DockItem(icon: AppIcons.chat, label: s.navChat, badge: unread),
                DockItem(icon: AppIcons.user, label: s.navMe),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}
