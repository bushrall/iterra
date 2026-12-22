import 'package:material_ui/material_ui.dart';
import '../../../app/theme/app_colors.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_shadows.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Button styles of the design system.
enum AppButtonVariant {
  /// Solid plum (cool blue in dark): the main action of a screen.
  primary,

  /// Primary + round arrow key at the end: commits (publish, send offer…).
  commit,

  /// Surface with hairline.
  secondary,

  /// Underlined text button.
  text,

  /// Red outline for destructive choices.
  destructiveOutline,

  /// Solid red for confirmed destructive actions.
  destructive,
}

enum AppButtonSize { regular, compact, small }

/// The one button of the app. Handles loading and disabled states.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.regular,
    this.icon,
    this.trailingIcon,
    this.tag,
    this.expand = false,
    this.loading = false,
    this.foreground,
    this.semanticLabel,
  });

  const AppButton.primary({super.key, required this.label, required this.onPressed, this.icon, this.trailingIcon, this.expand = false, this.loading = false, this.size = AppButtonSize.regular, this.semanticLabel})
      : variant = AppButtonVariant.primary,
        tag = null,
        foreground = null;

  const AppButton.commit({super.key, required this.label, required this.onPressed, this.icon, this.tag, this.expand = false, this.loading = false, this.size = AppButtonSize.regular, this.semanticLabel})
      : variant = AppButtonVariant.commit,
        trailingIcon = null,
        foreground = null;

  const AppButton.secondary({super.key, required this.label, required this.onPressed, this.icon, this.trailingIcon, this.expand = false, this.loading = false, this.size = AppButtonSize.regular, this.semanticLabel})
      : variant = AppButtonVariant.secondary,
        tag = null,
        foreground = null;

  const AppButton.text({super.key, required this.label, required this.onPressed, this.icon, this.foreground, this.expand = false, this.semanticLabel})
      : variant = AppButtonVariant.text,
        size = AppButtonSize.regular,
        trailingIcon = null,
        tag = null,
        loading = false;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final AppIcons? icon;
  final AppIcons? trailingIcon;

  /// Small pill before the label (e.g. the listed price on "Make an offer").
  final String? tag;
  final bool expand;
  final bool loading;

  /// Text colour override for [AppButtonVariant.text] (e.g. destructive links).
  final Color? foreground;
  final String? semanticLabel;

  bool get _enabled => onPressed != null && !loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final height = switch (size) {
      AppButtonSize.regular => AppDimensions.buttonHeight,
      AppButtonSize.compact => AppDimensions.buttonHeightCompact,
      AppButtonSize.small => AppDimensions.buttonHeightSmall,
    };
    final isText = variant == AppButtonVariant.text;

    late Color bg;
    late Color fg;
    List<BoxShadow> shadow = const [];
    Border? border;
    switch (variant) {
      case AppButtonVariant.primary || AppButtonVariant.commit:
        bg = c.primary;
        fg = c.onPrimary;
        shadow = AppShadows.primaryButton(c);
      case AppButtonVariant.secondary:
        bg = c.surface;
        fg = c.textPrimary;
        border = Border.all(color: c.line2);
      case AppButtonVariant.text:
        bg = Colors.transparent;
        fg = foreground ?? c.textPrimary;
      case AppButtonVariant.destructiveOutline:
        bg = Colors.transparent;
        fg = c.error;
        border = Border.all(color: c.error.withValues(alpha: .4));
      case AppButtonVariant.destructive:
        bg = c.destructive;
        fg = AppOverlays.onDark;
    }
    if (!_enabled && !isText && !loading) {
      bg = c.surface3;
      fg = c.textDisabled;
      shadow = const [];
      border = null;
    }

    final labelStyle = isText
        ? t.button.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: _enabled ? fg : c.textDisabled,
            decoration: TextDecoration.underline,
            decorationColor: c.line3,
            height: 1.2,
          )
        : (size == AppButtonSize.regular ? t.button : t.buttonSmall).copyWith(color: fg);

    final commitKey = variant == AppButtonVariant.commit;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (tag != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: c.isDark ? AppOverlays.pressSheenDark : AppOverlays.pressSheenLight,
              borderRadius: AppRadius.pillAll,
            ),
            child: Text(tag!, style: t.numOf(t.price.copyWith(fontSize: 12, color: fg), weight: FontWeight.w800)),
          ),
          const SizedBox(width: 8),
        ],
        if (icon != null) ...[AppIcon(icon!, size: 18, color: labelStyle.color, strokeWidth: 1.8), const SizedBox(width: 8)],
        Flexible(child: Text(label, style: labelStyle, maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (trailingIcon != null) ...[const SizedBox(width: 8), AppIcon(trailingIcon!, size: 18, color: labelStyle.color)],
      ],
    );

    Widget body = isText
        ? Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2), child: content)
        : AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.fast),
            height: height,
            padding: EdgeInsetsDirectional.only(
              start: size == AppButtonSize.regular ? (commitKey ? 22 : 24) : 16,
              end: commitKey ? height + 2 : (size == AppButtonSize.regular ? 24 : 16),
            ),
            decoration: BoxDecoration(color: bg, borderRadius: AppRadius.pillAll, boxShadow: shadow, border: border),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Opacity(opacity: loading ? 0 : 1, child: Center(widthFactor: 1, child: content)),
                if (loading) _LoadingDots(color: fg),
                if (commitKey)
                  PositionedDirectional(
                    end: -(height - 4),
                    top: 6,
                    child: _CommitKey(size: height - 12, enabled: _enabled),
                  ),
              ],
            ),
          );

    if (expand) body = SizedBox(width: double.infinity, child: body);
    return _PressScale(enabled: _enabled, onTap: onPressed, semanticLabel: semanticLabel ?? label, child: body);
  }
}

class _CommitKey extends StatelessWidget {
  const _CommitKey({required this.size, required this.enabled});
  final double size;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: enabled ? 1 : .4,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: c.primaryChip, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: AppIcon(AppIcons.arrowUpRight, size: 17, color: c.onPrimaryChip, strokeWidth: 2),
      ),
    );
  }
}

class _PressScale extends StatefulWidget {
  const _PressScale({required this.child, required this.onTap, required this.enabled, required this.semanticLabel});
  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final String semanticLabel;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.enabled ? widget.onTap : null,
      child: MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? widget.onTap : null,
          onTapDown: widget.enabled ? (_) => setState(() => _down = true) : null,
          onTapUp: widget.enabled ? (_) => setState(() => _down = false) : null,
          onTapCancel: () => setState(() => _down = false),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppDimensions.minTouchTarget - 8),
            child: AnimatedScale(
              scale: _down ? AppMotion.pressScale : 1,
              duration: AppMotion.of(context, AppMotion.press),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Three pulsing dots shown while a button is busy.
class _LoadingDots extends StatefulWidget {
  const _LoadingDots({required this.color});
  final Color color;

  @override
  State<_LoadingDots> createState() => _LoadingDotsState();
}

class _LoadingDotsState extends State<_LoadingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3.5),
              child: Opacity(
                opacity: i == 1 ? .6 + .4 * (1 - (_c.value * 2 - 1).abs()) : .4,
                child: Container(width: 6, height: 6, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)),
              ),
            ),
        ],
      ),
    );
  }
}
