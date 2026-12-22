import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_motion.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/l10n/app_strings.dart';

/// Thin 4 px progress bar.
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({super.key, required this.value, this.color, this.semanticLabel});
  final double value;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: semanticLabel,
      value: '${(value * 100).round()}%',
      child: Container(
        height: 4,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: c.surface3, borderRadius: BorderRadius.circular(4)),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: AnimatedFractionallySizedBox(
            duration: AppMotion.of(context, const Duration(milliseconds: 400)),
            curve: AppMotion.ease,
            widthFactor: value.clamp(0, 1),
            heightFactor: 1,
            child: Container(decoration: BoxDecoration(color: color ?? c.selected, borderRadius: BorderRadius.circular(4))),
          ),
        ),
      ),
    );
  }
}

/// Circular progress ring (draft widget, "waiting for the other person").
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.value, this.size = 38, this.thickness = 4, this.color, this.track, this.fill});
  final double value;
  final double size;
  final double thickness;
  final Color? color;
  final Color? track;

  /// Colour inside the ring (defaults to the surface).
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _RingPainter(value, thickness, color ?? c.selected, track ?? c.surface3, fill)),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.thickness, this.color, this.track, this.fill);
  final double value;
  final double thickness;
  final Color color;
  final Color track;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - thickness / 2;
    final center = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness;
    canvas.drawCircle(center, r, p..color = track);
    canvas.drawArc(Rect.fromCircle(center: center, radius: r), -math.pi / 2, 2 * math.pi * value, false, p..color = color);
    if (fill != null) canvas.drawCircle(center, r - thickness / 2, Paint()..color = fill!);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.value != value || o.color != color || o.track != track;
}

/// Onboarding step bars.
class StepIndicator extends StatelessWidget {
  const StepIndicator({super.key, required this.current, this.total = 3});
  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: context.strings.stepOf(current, total),
      child: Row(children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.medium),
              height: 4,
              decoration: BoxDecoration(color: i < current ? c.selected : c.line2, borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ],
      ]),
    );
  }
}
