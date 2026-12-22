import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_shadows.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

enum AppIconButtonStyle {
  /// Surface circle with hairline (default).
  surface,

  /// No background (on night headers).
  ghost,

  /// Frosted circle over images.
  glass,

  /// Filled with the selected colour (active favourite, steppers).
  solid,
}

/// Round 42 px icon button, optionally with a count badge.
class AppIconButton extends StatefulWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.style = AppIconButtonStyle.surface,
    this.size = AppDimensions.iconButton,
    this.iconSize,
    this.badge,
    this.showDot = false,
    this.selected,
    this.color,
    this.background,
  });

  final AppIcons icon;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final AppIconButtonStyle style;
  final double size;
  final double? iconSize;
  final int? badge;
  final bool showDot;
  final bool? selected;
  final Color? color;
  final Color? background;

  @override
  State<AppIconButton> createState() => _AppIconButtonState();
}

class _AppIconButtonState extends State<AppIconButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = widget.style;
    final bg = widget.background ??
        switch (s) {
          AppIconButtonStyle.surface => c.surface,
          AppIconButtonStyle.ghost => Colors.transparent,
          AppIconButtonStyle.glass => c.glass,
          AppIconButtonStyle.solid => c.selected,
        };
    final fg = widget.color ??
        switch (s) {
          AppIconButtonStyle.glass => c.onGlass,
          AppIconButtonStyle.solid => c.onSelected,
          _ => c.textPrimary,
        };
    Widget circle = Container(
      width: widget.size,
      height: widget.size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: s == AppIconButtonStyle.surface ? Border.all(color: c.line2) : null,
        boxShadow: s == AppIconButtonStyle.glass ? AppShadows.glass : null,
      ),
      child: AppIcon(widget.icon, size: widget.iconSize ?? (widget.size < 40 ? 17 : 20), color: fg),
    );
    if (s == AppIconButtonStyle.glass) {
      circle = ClipOval(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), child: circle));
    }
    final hasBadge = (widget.badge ?? 0) > 0 || widget.showDot;
    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.badge != null && widget.badge! > 0 ? '${widget.semanticLabel}, ${widget.badge}' : widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? .92 : 1,
          duration: AppMotion.of(context, AppMotion.press),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              circle,
              if (hasBadge)
                PositionedDirectional(
                  top: -2,
                  end: -2,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.badge,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.background, width: 2),
                    ),
                    child: widget.badge != null && widget.badge! > 0
                        ? Text('${widget.badge}',
                            style: context.text.numeric.copyWith(fontSize: 9.5, fontWeight: FontWeight.w900, color: c.onBadge, height: 1))
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
