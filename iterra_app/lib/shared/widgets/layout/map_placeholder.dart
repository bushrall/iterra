import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/l10n/app_strings.dart';

/// Abstract map (roads + meeting zone). The exact spot is only shared after
/// a reservation, so the app never shows a real map here.
class MapPlaceholder extends StatelessWidget {
  const MapPlaceholder({super.key, this.height = AppDimensions.mapHeight, this.zoneSize = 100, this.pins = const [], this.width});

  final double height;
  final double? width;
  final double zoneSize;

  /// Optional price pins: (label, x 0..1, y 0..1).
  final List<(String, double, double)> pins;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      image: true,
      label: context.strings.mapLabel,
      child: Container(
        height: height,
        width: width,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.line),
        ),
        child: LayoutBuilder(builder: (context, box) {
          Widget road(double top, double angle) => Positioned(
                top: box.maxHeight * top,
                left: -box.maxWidth * .1,
                width: box.maxWidth * 1.3,
                child: Transform.rotate(
                  angle: angle,
                  alignment: Alignment.centerLeft,
                  child: Container(height: 8, decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8))),
                ),
              );
          return Stack(children: [
            if (box.maxWidth > 100) road(.3, -.1),
            if (box.maxWidth > 100) road(.66, .16),
            Center(
              child: Container(
                width: zoneSize,
                height: zoneSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.isDark ? c.primary.withValues(alpha: .12) : c.primaryChip.withValues(alpha: .6),
                  border: Border.all(color: c.isDark ? c.primary : c.primary, width: 1.5),
                ),
              ),
            ),
            for (final (label, x, y) in pins)
              Positioned(
                left: box.maxWidth * x,
                top: box.maxHeight * y,
                child: Container(
                  height: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.offerBg, borderRadius: AppRadius.pillAll),
                  child: Text(label, style: context.text.label.copyWith(color: c.offer)),
                ),
              ),
          ]);
        }),
      ),
    );
  }
}
