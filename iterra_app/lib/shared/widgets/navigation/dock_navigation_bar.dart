import 'dart:ui';
import '../../../app/theme/app_colors.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_gradients.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_shadows.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// One destination of the dock.
class DockItem {
  const DockItem({required this.icon, required this.label, this.badge = 0, this.isSellKey = false});
  final AppIcons icon;
  final String label;
  final int badge;
  final bool isSellKey;
}

/// The floating glass dock: icon-only items, the active one becomes a cool
/// blue pill with its label, and Sell is a brushed-silver circle.
class DockNavigationBar extends StatelessWidget {
  const DockNavigationBar({super.key, required this.items, required this.currentIndex, required this.onSelect});

  final List<DockItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: ClipRRect(
        borderRadius: AppRadius.pillAll,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: AppDimensions.dockHeight,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: c.dock,
              borderRadius: AppRadius.pillAll,
              boxShadow: AppShadows.dock,
              border: Border.all(color: AppOverlays.dockBorder),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                _DockButton(item: items[i], active: i == currentIndex, onTap: () => onSelect(i)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({required this.item, required this.active, required this.onTap});
  final DockItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final d = AppMotion.of(context, AppMotion.fast);
    Widget child;
    if (item.isSellKey) {
      child = Container(
        width: AppDimensions.dockItem,
        height: AppDimensions.dockItem,
        alignment: Alignment.center,
        decoration: const BoxDecoration(gradient: AppGradients.silver, shape: BoxShape.circle, boxShadow: AppShadows.silverKey),
        child: AppIcon(item.icon, size: 21, color: AppOverlays.sellKeyIcon),
      );
    } else {
      final fg = active ? c.onDockActive : AppOverlays.dockInactive;
      child = AnimatedContainer(
        duration: d,
        height: AppDimensions.dockItem,
        constraints: const BoxConstraints(minWidth: AppDimensions.dockItem),
        padding: EdgeInsets.symmetric(horizontal: active ? 16 : 13),
        decoration: BoxDecoration(color: active ? c.dockActive : Colors.transparent, borderRadius: AppRadius.pillAll),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            AppIcon(item.icon, size: 21, color: fg),
            if (active) ...[const SizedBox(width: 7), Text(item.label, style: t.chip.copyWith(color: fg))],
          ]),
          if (item.badge > 0)
            PositionedDirectional(
              top: 7 - 2,
              end: active ? -8 : -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16),
                height: 16,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.badge,
                  borderRadius: AppRadius.pillAll,
                  border: Border.all(color: AppOverlays.dockBadgeRing, width: 2),
                ),
                child: Text('${item.badge}', style: t.numeric.copyWith(fontSize: 9.5, fontWeight: FontWeight.w900, height: 1, color: c.onBadge)),
              ),
            ),
        ]),
      );
    }
    return Semantics(
      button: true,
      selected: active,
      label: item.badge > 0 ? '${item.label}, ${item.badge}' : item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
    );
  }
}
