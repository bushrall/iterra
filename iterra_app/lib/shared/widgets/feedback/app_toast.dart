import 'dart:async';
import '../../../app/theme/app_colors.dart';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_shadows.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';

/// Short confirmation message ("Saved · we'll tell you if the price drops").
/// Shown above the dock on the root overlay, so it survives navigation and
/// stays visible over bottom sheets. Announced to screen readers.
abstract final class AppToast {
  static OverlayEntry? _entry;
  static Timer? _timer;

  static void show(BuildContext context, String message, {AppIcons icon = AppIcons.check, Duration duration = AppMotion.toast, OverlayState? on}) {
    // [on]: for callers above the navigator, which find no overlay themselves.
    final overlay = on ?? Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    dismiss();
    final theme = Theme.of(context);
    final textDirection = Directionality.of(context);
    SemanticsService.sendAnnouncement(View.of(context), message, textDirection);
    _entry = OverlayEntry(
      builder: (_) => Theme(
        data: theme,
        child: Directionality(textDirection: textDirection, child: _Toast(message: message, icon: icon, duration: duration)),
      ),
    );
    overlay.insert(_entry!);
    _timer = Timer(duration, dismiss);
  }

  static void dismiss() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _Toast extends StatefulWidget {
  const _Toast({required this.message, required this.icon, required this.duration});
  final String message;
  final AppIcons icon;
  final Duration duration;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final AnimationController _drain = AnimationController(vsync: this, duration: widget.duration)..forward();

  @override
  void dispose() {
    _drain.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Positioned(
      left: 16,
      right: 16,
      bottom: 100 + (bottom > 0 ? bottom - 20 : 0),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppMotion.of(context, AppMotion.medium),
        curve: AppMotion.ease,
        builder: (context, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child)),
        child: Material(
          color: Colors.transparent,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: c.toast, borderRadius: BorderRadius.circular(AppRadius.photo), boxShadow: AppShadows.overlay(c)),
            child: Stack(children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 10, 16, 10),
                child: Row(children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.toastAccent, borderRadius: BorderRadius.circular(10)),
                    child: AppIcon(widget.icon, size: 18, color: c.onToastAccent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(widget.message,
                        style: context.text.small.copyWith(color: AppOverlays.onDark, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                ]),
              ),
              PositionedDirectional(
                start: 0,
                bottom: 0,
                end: 0,
                child: AnimatedBuilder(
                  animation: _drain,
                  builder: (context, _) => FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 1 - _drain.value,
                    child: Container(height: 2, color: c.toastAccent),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
