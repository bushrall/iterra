import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_gradients.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../shared/widgets/indicators/price_text.dart';

/// "Price check": where the asking price sits within the typical range.
class PriceCheckCard extends StatelessWidget {
  const PriceCheckCard({super.key, required this.listing});
  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final r = listing.priceRange;
    final pos = r.position(listing.price);
    return Semantics(
      label: '${s.priceCheck}: ${s.typicalRange} ${Formatters.amount(r.low)}–${Formatters.amount(r.high)} ${s.currency}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.cardAll, border: Border.all(color: c.line), boxShadow: AppShadows.card(c)),
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(s.priceCheck, style: t.title3)),
              NumText('${r.similarSold} ', style: t.caption),
              Text(s.similarSold, style: t.caption),
            ]),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 28,
              child: LayoutBuilder(builder: (context, box) {
                final x = box.maxWidth * pos - 12;
                return Stack(children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 10,
                    child: Container(height: 8, decoration: BoxDecoration(gradient: AppGradients.priceRange, borderRadius: BorderRadius.circular(8))),
                  ),
                  PositionedDirectional(
                    start: x,
                    top: 2,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: c.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.textPrimary, width: 2),
                        boxShadow: AppShadows.raised(c),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(children: [
              NumText(Formatters.amount(r.low), style: t.caption),
              Expanded(child: Text(s.typicalRange, textAlign: TextAlign.center, style: t.caption)),
              NumText(Formatters.amount(r.high), style: t.caption),
            ]),
          ]),
        ),
      ),
    );
  }
}
