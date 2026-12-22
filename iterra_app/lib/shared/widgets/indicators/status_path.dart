import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/l10n/app_strings.dart';

/// Where a deal stands: Listed → Reserved → Handover → Reviewed.
/// [stage] is the index of the current step; earlier steps are done.
class StatusPath extends StatelessWidget {
  const StatusPath({super.key, required this.stage, this.labels});

  final int stage;

  /// Custom step labels (defaults to the four deal steps).
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.strings;
    final steps = labels ?? [s.pathListed, s.pathReserved, s.pathHandover, s.pathReviewed];
    return Semantics(
      label: '${steps.take(stage + 1).join(', ')} (${stage + 1}/${steps.length})',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 12),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.line)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  height: 14,
                  child: Stack(clipBehavior: Clip.none, children: [
                    if (i < steps.length - 1)
                      PositionedDirectional(
                        start: 16,
                        end: 4,
                        top: 6,
                        child: Container(height: 2, decoration: BoxDecoration(color: i < stage ? c.selected : c.line2, borderRadius: BorderRadius.circular(2))),
                      ),
                    _Dot(done: i < stage, current: i == stage),
                  ]),
                ),
                const SizedBox(height: 8),
                Text(
                  steps[i],
                  style: context.text.label.copyWith(color: i <= stage ? c.textPrimary : c.textTertiary),
                  maxLines: 2,
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.done, required this.current});
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? c.selected : current ? AppPalette.coolBlue : c.surface,
        border: Border.all(
          color: done ? c.selected : current ? AppPalette.plum : c.line3,
          width: current ? 2 : 1.5,
        ),
      ),
    );
  }
}
