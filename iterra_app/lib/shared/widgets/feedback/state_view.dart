import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../layout/accent_text.dart';

/// Empty, error and permission states: a framed figure, a meta line,
/// a headline with an accent phrase, an explanation and actions.
class StateView extends StatelessWidget {
  const StateView({
    super.key,
    required this.title,
    required this.body,
    this.meta,
    this.icon,
    this.figure,
    this.actions = const [],
    this.figureAspectRatio = 16 / 10,
    this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 24),
  });

  /// Headline with optional `*accent*`.
  final String title;
  final String body;
  final String? meta;

  /// Icon in the dotted figure (defaults to a large "0").
  final AppIcons? icon;

  /// Custom figure content (replaces the dotted icon figure).
  final Widget? figure;
  final List<Widget> actions;
  final double figureAspectRatio;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: figureAspectRatio,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(AppRadius.panel),
                border: Border.all(color: c.line),
              ),
              child: figure ??
                  CustomPaint(
                    painter: DotGridPainter(c.line3),
                    child: Center(
                      child: icon != null
                          ? AppIcon(icon!, size: 28, color: c.textTertiary)
                          : Text('0', style: t.numeric.copyWith(fontSize: 110, height: .8, color: c.textDisabled)),
                    ),
                  ),
            ),
          ),
          const SizedBox(height: 18),
          if (meta != null) ...[Text(meta!, style: t.meta), const SizedBox(height: 10)],
          AccentText(title, style: t.title2),
          const SizedBox(height: 10),
          Text(body, style: t.body),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 18),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Dotted background used by state figures.
class DotGridPainter extends CustomPainter {
  const DotGridPainter(this.color, {this.spacing = 9});
  final Color color;
  final double spacing;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), .9, p);
      }
    }
  }

  @override
  bool shouldRepaint(DotGridPainter old) => old.color != color;
}
