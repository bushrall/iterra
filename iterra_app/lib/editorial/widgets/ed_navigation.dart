import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../data/repositories/user_repository.dart';
import '../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../shared/widgets/indicators/avatar.dart';
import '../../shared/widgets/layout/pressable.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';

/// Hosts the five tab branches under the editorial floating navigation.
/// Same [StatefulNavigationShell] as the original dock: each tab keeps its
/// own stack and scroll position.
class EdMainShell extends StatelessWidget {
  const EdMainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: context.ed.c.ground,
      body: Stack(children: [
        Positioned.fill(child: shell),
        Positioned(
          left: 0,
          right: 0,
          bottom: (bottom > 0 ? bottom - 6 : 0) + 14,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: EdFloatingNav(
                currentIndex: shell.currentIndex,
                onSelect: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The floating navigation of the references, mapped onto Iterra's five
/// tabs: a profile pill ("Hi, Meriem") on the start side, a compact capsule
/// with Home · Saved · Messages in the middle, the Sell disc on the end.
/// Branch order: 0 home, 1 saved, 2 sell, 3 messages, 4 me.
class EdFloatingNav extends StatelessWidget {
  const EdFloatingNav({super.key, required this.currentIndex, required this.onSelect});
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final unread = context.select<ConversationsController, int>((c) => c.unreadTotal);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(children: [
        Flexible(child: _ProfilePill(selected: currentIndex == 4, onTap: () => onSelect(4))),
        const SizedBox(width: 8),
        _Capsule(children: [
          _NavIcon(icon: AppIcons.home, label: s.navHome, selected: currentIndex == 0, onTap: () => onSelect(0)),
          _NavIcon(icon: AppIcons.heart, label: s.navSaved, selected: currentIndex == 1, onTap: () => onSelect(1)),
          _NavIcon(icon: AppIcons.chat, label: s.navChat, selected: currentIndex == 3, badge: unread, onTap: () => onSelect(3)),
        ]),
        const SizedBox(width: 8),
        _SellDisc(selected: currentIndex == 2, label: s.navSell, onTap: () => onSelect(2)),
      ]),
    );
  }
}

BoxDecoration _floatDecoration(EdColors c, {Color? color}) => BoxDecoration(
      color: color ?? c.float,
      borderRadius: BorderRadius.circular(EdRadius.pill),
      border: c.isDark ? Border.all(color: c.line) : null,
      boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 24, offset: Offset(0, 8))],
    );

class _ProfilePill extends StatelessWidget {
  const _ProfilePill({required this.selected, required this.onTap});
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final c = ed.c;
    final s = context.strings;
    final name = context.select<SessionController, String>((x) => x.displayName).split(' ').first;
    final me = context.watch<UserRepository>().me;
    final fg = selected ? c.onInverse : c.onFloat;
    return LayoutBuilder(builder: (context, limits) {
      // On the narrowest phones only the picture fits.
      final named = limits.maxWidth >= 110;
      return Pressable(
        onTap: onTap,
        selected: selected,
        scale: .96,
        semanticLabel: s.navMe,
        child: AnimatedContainer(
          duration: EdMotion.of(context, EdMotion.medium),
          curve: EdMotion.ease,
          height: 52,
          padding: named ? const EdgeInsetsDirectional.fromSTEB(5, 5, 16, 5) : const EdgeInsets.all(4),
          decoration: _floatDecoration(c, color: selected ? c.inverse : null),
          child: ExcludeSemantics(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Avatar(asset: me.avatar, name: me.name, size: 42),
              if (named) const SizedBox(width: 9),
              if (named) Flexible(
                child: Text(s.edHi(name), maxLines: 1, overflow: TextOverflow.ellipsis, style: ed.t.small.copyWith(color: fg, fontWeight: FontWeight.w500, fontSize: 13)),
              ),
            ]),
          ),
        ),
      );
    });
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
        height: 52,
        padding: const EdgeInsets.all(4),
        decoration: _floatDecoration(context.ed.c),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      );
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({required this.icon, required this.label, required this.selected, required this.onTap, this.badge = 0});
  final AppIcons icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final c = context.ed.c;
    final fg = selected ? c.onInverse : c.onFloat;
    return Pressable(
      onTap: onTap,
      selected: selected,
      scale: .9,
      semanticLabel: badge > 0 ? '$label, $badge' : label,
      child: AnimatedContainer(
        duration: EdMotion.of(context, EdMotion.medium),
        curve: EdMotion.ease,
        width: 48,
        height: 44,
        decoration: BoxDecoration(color: selected ? c.inverse : Colors.transparent, borderRadius: BorderRadius.circular(EdRadius.pill)),
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          AppIcon(selected && icon == AppIcons.heart ? AppIcons.heartFilled : icon, size: 20, color: fg),
          if (badge > 0)
            PositionedDirectional(
              top: 8,
              end: 9,
              child: Container(width: 8, height: 8, decoration: BoxDecoration(color: EdPalette.blush, shape: BoxShape.circle, border: Border.all(color: selected ? c.inverse : c.float, width: 1.5))),
            ),
        ]),
      ),
    );
  }
}

class _SellDisc extends StatelessWidget {
  const _SellDisc({required this.selected, required this.label, required this.onTap});
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ed.c;
    return Pressable(
      onTap: onTap,
      selected: selected,
      scale: .9,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: EdMotion.of(context, EdMotion.medium),
        curve: EdMotion.ease,
        width: 52,
        height: 52,
        decoration: _floatDecoration(c, color: selected ? EdPalette.lilac : c.inverse),
        alignment: Alignment.center,
        child: AppIcon(AppIcons.plus, size: 22, color: selected ? EdPalette.ink : c.onInverse),
      ),
    );
  }
}
