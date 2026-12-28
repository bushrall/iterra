import 'package:flutter/foundation.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../data/models/search_filters.dart';
import '../../../../data/reference/category_catalog.dart';
import '../controllers/listing_search_controller.dart';

/// Localised labels for [SortOrder].
extension SortOrderLabels on SortOrder {
  String long(AppStrings s) => switch (this) {
        SortOrder.nearest => s.sortNearestFirst,
        SortOrder.newest => s.sortNewest,
        SortOrder.priceLow => s.sortLowHigh,
        SortOrder.priceHigh => s.sortHighLow,
      };

  String short(AppStrings s) => switch (this) {
        SortOrder.nearest => s.sortNearestShort,
        SortOrder.newest => s.sortNewest,
        SortOrder.priceLow => s.sortPriceUp,
        SortOrder.priceHigh => s.sortPriceDown,
      };
}

/// The section and attribute filters in words, for the results screens.
extension CategoryFilterLabels on SearchFilters {
  /// The section chosen, or null.
  String? sectionLabel(AppStrings s) {
    final section = categoryId == null ? null : CategoryCatalog.of(categoryId!).subcategory(subcategoryId);
    return section == null ? null : s.of(section.label);
  }

  /// Each active one with what removes it.
  List<(String, VoidCallback)> detailLabels(AppStrings s, ListingSearchController search) => [
        if (sectionLabel(s) case final label?) (label, () => search.setSubcategory(null)),
        for (final a in availableAttributes)
          for (final v in attributes[a.key] ?? const <String>{})
            (
              // "Zara" speaks for itself; "Other" or a typed text does not.
              a.input == AttributeInput.options && !a.isOther(v) ? s.of(a.textOf(v)) : '${s.of(a.label)}: ${s.of(a.textOf(v))}',
              () => search.removeAttribute(a.key, v),
            ),
      ];
}
