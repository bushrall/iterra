import '../../core/l10n/localized_text.dart';
import 'stock.dart';

/// A size, a color, or both: what makes one kind of the item.
class VariantChoice {
  const VariantChoice({this.size, this.color});
  final LocalizedText? size;
  final LocalizedText? color;

  /// "M · Black".
  LocalizedText get label {
    final parts = [?size, ?color];
    return LocalizedText(
      parts.map((p) => p.en).join(' · '),
      parts.map((p) => p.fr).join(' · '),
      parts.map((p) => p.ar).join(' · '),
    );
  }

  @override
  bool operator ==(Object other) => other is VariantChoice && other.size?.en == size?.en && other.color?.en == color?.en;
  @override
  int get hashCode => Object.hash(size?.en, color?.en);
}

/// One combination of a listing, with its own units.
class ListingVariant {
  const ListingVariant({required this.id, required this.choice, required this.stock});

  /// Number on the backend.
  final int id;
  final VariantChoice choice;
  final ListingStock stock;

  int get available => stock.available;
}

/// One combination as the seller prepares it. The texts are values of the
/// category catalogue (the English option, or what was typed); empty: the
/// listing has no such choice.
class DraftVariant {
  const DraftVariant({this.size = '', this.color = '', this.quantity = 1});

  factory DraftVariant.fromJson(Map<String, dynamic> j) =>
      DraftVariant(size: j['size'] as String? ?? '', color: j['color'] as String? ?? '', quantity: j['quantity'] as int? ?? 1);

  final String size;
  final String color;

  /// Zero: it exists but is not in stock.
  final int quantity;

  Map<String, Object> toJson() => {'size': size, 'color': color, 'quantity': quantity};

  bool sameChoice(DraftVariant o) => o.size == size && o.color == color;
  DraftVariant withQuantity(int quantity) => DraftVariant(size: size, color: color, quantity: quantity);

  /// Every combination of [sizes] and [colors]. Those already in [current]
  /// keep their quantity.
  static List<DraftVariant> grid(Iterable<String> sizes, Iterable<String> colors, List<DraftVariant> current) => [
        if (sizes.isNotEmpty || colors.isNotEmpty)
          for (final size in sizes.isEmpty ? const [''] : sizes)
            for (final color in colors.isEmpty ? const [''] : colors)
              DraftVariant(
                size: size,
                color: color,
                quantity: (current.where((v) => v.size == size && v.color == color).firstOrNull ??
                            // The first color, or size, was just added.
                            current.where((v) => v.size == size && v.color.isEmpty || v.color == color && v.size.isEmpty).firstOrNull)
                        ?.quantity ??
                    1,
              ),
      ];
}
