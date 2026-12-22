import '../../../core/l10n/localized_text.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/listing_draft.dart';

enum SellFieldType { text, chips }

/// One category-specific question of the guided sell form.
class SellField {
  const SellField.text(this.key, this.label, {this.placeholder = '', this.suffix})
      : type = SellFieldType.text,
        options = const [],
        optionSuffix = null;

  const SellField.chips(this.key, this.label, this.options, {this.optionSuffix})
      : type = SellFieldType.chips,
        placeholder = '',
        suffix = null;

  final String key;
  final LocalizedText label;
  final SellFieldType type;
  final String placeholder;
  final String? suffix;
  final List<LocalizedText> options;
  final String? optionSuffix;
}

/// What the form asks for each category, plus its typical price range.
/// Categories without their own entry use [generic].
abstract final class SellFormConfig {
  static const clothing = [
    SellField.chips('size', LocalizedText('Size', 'Taille', 'المقاس'), [
      LocalizedText.all('XS'),
      LocalizedText.all('S'),
      LocalizedText.all('M'),
      LocalizedText.all('L'),
      LocalizedText.all('XL'),
    ]),
    SellField.text('brand', LocalizedText('Brand', 'Marque', 'العلامة'), placeholder: 'Zara'),
    SellField.text('measures', LocalizedText('Measurements', 'Mesures', 'القياسات'),
        placeholder: 'Chest 52 · Length 70 cm', suffix: 'cm'),
  ];

  static const phones = [
    SellField.text('model', LocalizedText('Model', 'Modèle', 'الطراز'), placeholder: 'iPhone 11'),
    SellField.chips('storage', LocalizedText('Storage', 'Stockage', 'السعة'),
        [LocalizedText.all('64'), LocalizedText.all('128'), LocalizedText.all('256'), LocalizedText.all('512')],
        optionSuffix: ' GB'),
    SellField.text('battery', LocalizedText('Battery health', 'Santé batterie', 'صحة البطارية'), placeholder: '87', suffix: '%'),
    SellField.chips('network', LocalizedText('Network', 'Réseau', 'الشبكة'), [
      LocalizedText('Unlocked', 'Débloqué', 'مفتوح'),
      LocalizedText.all('Djezzy'),
      LocalizedText.all('Mobilis'),
      LocalizedText.all('Ooredoo'),
    ]),
  ];

  static const home = [
    SellField.text('dims', LocalizedText('Dimensions', 'Dimensions', 'الأبعاد'), placeholder: '120 × 60 × 75', suffix: 'cm'),
    SellField.text('material', LocalizedText('Material', 'Matière', 'الخامة'), placeholder: 'Oak'),
    SellField.chips('assembly', LocalizedText('Assembly', 'Montage', 'التركيب'),
        [LocalizedText('Assembled', 'Monté', 'مركّب'), LocalizedText('Flat-packed', 'En kit', 'مفكّك')]),
  ];

  static const generic = [
    SellField.text('what', LocalizedText('What is it?', 'Qu’est-ce que c’est ?', 'ما هو؟')),
    SellField.text('brand', LocalizedText('Brand (optional)', 'Marque (facultatif)', 'العلامة (اختياري)')),
  ];

  static List<SellField> fieldsFor(String categoryId) => switch (categoryId) {
        'clothing' => clothing,
        'phones' => phones,
        'home' => home,
        _ => generic,
      };

  /// Typical selling range for similar items, used for price guidance.
  static (int, int) typicalRange(String categoryId) => switch (categoryId) {
        'clothing' => (4200, 5500),
        'phones' => (52000, 64000),
        'home' => (3500, 5500),
        _ => (1500, 3000),
      };

  /// A price far above similar items triggers a warning.
  static bool isTooHigh(String categoryId, int price) => price > typicalRange(categoryId).$2 * 1.4;

  static const maxPhotos = 8;

  /// Option pre-selected in a chips question until the seller picks one.
  static const defaultChipIndex = 1;

  /// The answers of a draft as specification lines for the published listing.
  static List<ListingAttribute> attributesOf(ListingDraft d) => [
        for (final f in fieldsFor(d.categoryId))
          if (f.type == SellFieldType.chips && f.options.isNotEmpty)
            ListingAttribute(f.label, f.options[(d.chipValues[f.key] ?? defaultChipIndex).clamp(0, f.options.length - 1)].withSuffix(f.optionSuffix ?? ''))
          else if (f.type == SellFieldType.text && (d.fieldValues[f.key] ?? '').trim().isNotEmpty)
            ListingAttribute(f.label, LocalizedText.all('${d.fieldValues[f.key]!.trim()}${f.suffix == null ? '' : ' ${f.suffix}'}')),
      ];
}
