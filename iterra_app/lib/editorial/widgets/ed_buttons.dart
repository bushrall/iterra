import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes/route_names.dart';
import '../../core/icons/app_icons.dart';
import '../../core/l10n/app_strings.dart';
import '../../shared/widgets/layout/pressable.dart';
import '../design/ed_palette.dart';
import '../design/ed_theme.dart';
import '../design/ed_tokens.dart';

enum EdButtonStyle {
  /// Solid black (white in dark): the one main action.
  solid,

  /// Hairline outline.
  outline,

  /// Pastel block (occasional colour composition).
  accent,

  /// Text only, uppercase.
  ghost,

  /// Solid dark red: removes something for good.
  danger,
}

/// Pill / block button of the editorial design. `onPressed: null` disables.
class EdButton extends StatelessWidget {
  const EdButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = EdButtonStyle.solid,
    this.icon,
    this.trailingIcon,
    this.expand = false,
    this.height = 54,
    this.tag,
    this.square = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final EdButtonStyle style;
  final AppIcons? icon;
  final AppIcons? trailingIcon;
  final bool expand;
  final double height;

  /// Small trailing value (a price, a count).
  final String? tag;

  /// Square-cornered block (the SSENSE "ADD TO BAG" bar) instead of a pill.
  final bool square;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final c = ed.c;
    final enabled = onPressed != null;
    final (bg, fg, border) = switch (style) {
      EdButtonStyle.solid => (c.inverse, c.onInverse, null),
      EdButtonStyle.outline => (Colors.transparent, c.ink, Border.all(color: c.ink.withValues(alpha: .7))),
      EdButtonStyle.accent => (c.accent, c.onAccent, null),
      EdButtonStyle.ghost => (Colors.transparent, c.ink, null),
      EdButtonStyle.danger => (EdPalette.darkRed, EdPalette.white, null),
    };
    final text = Text(
      ed.upper(label),
      style: ed.t.button.copyWith(color: fg),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[AppIcon(icon!, size: 16, color: fg), const SizedBox(width: 8)],
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: text)),
        if (tag != null) ...[
          const SizedBox(width: 10),
          Text(tag!, style: ed.t.price.copyWith(color: fg.withValues(alpha: .7), fontSize: 13)),
        ],
        if (trailingIcon != null) ...[const SizedBox(width: 8), AppIcon(trailingIcon!, size: 16, color: fg)],
      ],
    );
    return Pressable(
      onTap: onPressed,
      scale: .97,
      semanticLabel: tag == null ? label : '$label, $tag',
      child: AnimatedOpacity(
        duration: EdMotion.of(context, EdMotion.fast),
        opacity: enabled ? 1 : .38,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: style == EdButtonStyle.ghost ? 8 : 22),
          decoration: BoxDecoration(
            color: bg,
            border: border,
            borderRadius: BorderRadius.circular(square ? 4 : EdRadius.pill),
          ),
          child: ExcludeSemantics(child: content),
        ),
      ),
    );
  }
}

enum EdCircleStyle {
  /// White (charcoal in dark) floating disc with a soft shadow.
  float,

  /// Translucent disc over photographs.
  glass,

  /// Solid black / white disc.
  inverse,

  /// No fill.
  plain,
}

/// Round floating control (back, search, favourite, share).
class EdCircleButton extends StatelessWidget {
  const EdCircleButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.style = EdCircleStyle.float,
    this.size = 44,
    this.badge,
    this.selected,
    this.iconColor,
  });

  final AppIcons icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final EdCircleStyle style;
  final double size;
  final int? badge;
  final bool? selected;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.ed.c;
    final (bg, fg) = switch (style) {
      EdCircleStyle.float => (c.float, c.onFloat),
      EdCircleStyle.glass => (EdPalette.white.withValues(alpha: .86), EdPalette.ink),
      EdCircleStyle.inverse => (c.inverse, c.onInverse),
      EdCircleStyle.plain => (Colors.transparent, c.ink),
    };
    return Pressable(
      onTap: onPressed,
      scale: .92,
      selected: selected,
      semanticLabel: badge == null || badge == 0 ? semanticLabel : '$semanticLabel, $badge',
      child: SizedBox(
        width: size < 44 ? 44 : size,
        height: size < 44 ? 44 : size,
        child: Center(
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: style == EdCircleStyle.glass ? Border.all(color: const Color(0x1A0D0D0D), width: .8) : null,
                boxShadow: (style == EdCircleStyle.float || style == EdCircleStyle.glass) && !c.isDark
                    ? const [BoxShadow(color: Color(0x140D0D0D), blurRadius: 18, offset: Offset(0, 6))]
                    : null,
              ),
              alignment: Alignment.center,
              child: AppIcon(icon, size: size * .42, color: iconColor ?? fg),
            ),
            if (badge != null && badge! > 0)
              PositionedDirectional(
                top: -2,
                end: -2,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(color: EdPalette.blush, borderRadius: BorderRadius.circular(9), border: Border.all(color: c.ground, width: 1.5)),
                  alignment: Alignment.center,
                  child: Text('$badge', style: context.ed.t.index.copyWith(color: EdPalette.ink, fontSize: 9.5)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Back control: pops, or goes home when there is nothing to pop.
class EdBackButton extends StatelessWidget {
  const EdBackButton({super.key, this.style = EdCircleStyle.float, this.icon = AppIcons.back, this.onPressed});
  final EdCircleStyle style;
  final AppIcons icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => EdCircleButton(
        icon: icon,
        style: style,
        semanticLabel: context.strings.back,
        onPressed: onPressed ?? () => context.canPop() ? context.pop() : context.go(Routes.home),
      );
}
