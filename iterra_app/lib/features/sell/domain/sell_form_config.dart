import '../../../data/models/listing.dart';
import '../../../data/models/listing_draft.dart';
import '../../../data/reference/category_catalog.dart';

/// What the sell form needs besides the [CategoryCatalog]: price guidance,
/// the photo limit, and how a draft's answers become category details.
abstract final class SellFormConfig {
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

  /// Drafts saved before the [CategoryCatalog] kept the position of the chip
  /// that was picked. Its text, in the order the form had then.
  static const _formerChips = {
    'size': ['XS', 'S', 'M', 'L', 'XL'],
    'storage': ['64 GB', '128 GB', '256 GB', '512 GB'],
    'network': ['Unlocked', 'Djezzy', 'Mobilis', 'Ooredoo'],
    'assembly': ['Assembled', 'Flat-packed'],
  };

  /// The category details written in [d].
  static CategoryDetails detailsOf(ListingDraft d) => _details(d.fieldValues, d.chipValues);

  static CategoryDetails savedDetails(SavedDraft d) => _details(d.fieldValues, d.chipValues);

  static CategoryDetails _details(Map<String, String> fieldValues, Map<String, int> chipValues) => CategoryDetails(
        subcategoryId: fieldValues[CategoryCatalog.sectionKey],
        values: {
          for (final e in chipValues.entries) e.key: ?_formerChips[e.key]?.elementAtOrNull(e.value),
          for (final e in fieldValues.entries)
            if (e.key != CategoryCatalog.sectionKey) e.key: e.value,
        },
      );

  /// The answers of a draft as specification lines for the published listing.
  static List<ListingAttribute> attributesOf(ListingDraft d) {
    final details = detailsOf(d);
    if (d.variants.isEmpty) return CategoryCatalog.write(d.categoryId, details);
    // The sizes and colors are chosen by the buyer: they are not one more
    // line that says something else.
    return CategoryCatalog.write(
      d.categoryId,
      CategoryDetails(
        subcategoryId: details.subcategoryId,
        unknown: details.unknown,
        values: {
          for (final e in details.values.entries)
            if (!CategoryCatalog.variantKeys.contains(e.key)) e.key: e.value,
        },
      ),
    );
  }
}
