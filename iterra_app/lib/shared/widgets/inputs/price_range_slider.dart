import 'package:material_ui/material_ui.dart';
import '../../../app/theme/app_colors.dart';

import '../../../app/theme/theme_context.dart';

/// Two-thumb range slider styled like the design (4 px track, white thumbs).
class PriceRangeSlider extends StatelessWidget {
  const PriceRangeSlider({super.key, required this.values, required this.min, required this.max, required this.onChanged, this.divisions, this.semanticFormatter});

  final RangeValues values;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<RangeValues> onChanged;
  final SemanticFormatterCallback? semanticFormatter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: c.selected,
        inactiveTrackColor: c.surface3,
        thumbColor: AppOverlays.onDark,
        overlayColor: c.selected.withValues(alpha: .08),
        rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 13, elevation: 3, pressedElevation: 5),
        rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
        showValueIndicator: ShowValueIndicator.never,
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
      ),
      child: RangeSlider(
        values: values,
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
        semanticFormatterCallback: semanticFormatter,
      ),
    );
  }
}
