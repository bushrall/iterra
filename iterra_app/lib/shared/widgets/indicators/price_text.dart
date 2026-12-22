import 'package:material_ui/material_ui.dart';

import '../../../app/theme/theme_context.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';

/// A price in dot-matrix digits with a small currency suffix.
/// Prices always read left-to-right, even in Arabic.
class PriceText extends StatelessWidget {
  const PriceText(this.amount, {super.key, this.size = 15, this.color, this.prefix = '', this.large = false, this.showCurrency = true});

  /// Large display price (42 px, product detail and offer sheet).
  const PriceText.large(this.amount, {super.key, this.size = 42, this.color, this.prefix = '', this.showCurrency = true}) : large = true;

  final int amount;
  final double size;
  final Color? color;
  final String prefix;
  final bool large;
  final bool showCurrency;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final base = large ? t.priceXL : t.price;
    final numStyle = base.copyWith(fontSize: size, color: color ?? base.color);
    final cur = t.priceCurrency.copyWith(fontSize: large ? 11 : 9.5, color: color?.withValues(alpha: .65));
    final s = context.strings;
    return Semantics(
      label: '${Formatters.amount(amount)} ${s.currency}',
      excludeSemantics: true,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '$prefix${Formatters.amount(amount)}', style: numStyle),
            if (showCurrency) TextSpan(text: large ? '  ${s.currency}' : ' ${s.currency}', style: cur),
          ]),
          maxLines: 1,
          softWrap: false,
        ),
      ),
    );
  }
}

/// "Nº 0241" in the dot-matrix face.
class CatalogueNumber extends StatelessWidget {
  const CatalogueNumber(this.no, {super.key, this.style});
  final int no;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(Formatters.catalogue(no), style: t.numOf(style ?? t.meta)),
    );
  }
}

/// Inline numbers / codes in the dot-matrix face (counts, times, codes).
class NumText extends StatelessWidget {
  const NumText(this.text, {super.key, this.style, this.weight = FontWeight.w700});
  final String text;
  final TextStyle? style;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(text, style: t.numOf(style ?? t.caption, weight: weight)),
    );
  }
}
