import 'package:flutter/foundation.dart';

import '../reference/category_catalog.dart';
import 'reference_data.dart';

enum SortOrder { nearest, newest, priceLow, priceHigh }

/// The state of the search & filter controls.
class SearchFilters {
  const SearchFilters({
    this.query = '',
    this.categoryId,
    this.subcategoryId,
    this.attributes = const {},
    this.minPrice = 0,
    this._maxPrice,
    this.conditions = const {},
    this.wilayas = const {},
    this.sort = SortOrder.nearest,
  });

  /// Top of the price slider when no category is chosen (and of the budget
  /// chosen at the start). A category may go higher, see [priceCeiling].
  static const int maxPriceLimit = CategoryCatalog.defaultPriceCeiling;
  static const int priceStep = 500;

  final String query;

  /// null means "all categories".
  final String? categoryId;

  /// Section of the category (women's wear, laptops…). Null: all of them.
  final String? subcategoryId;

  /// Values picked for the attributes of the category, by attribute key
  /// (see [CategoryAttribute]). One of them must match.
  final Map<String, Set<String>> attributes;
  final int minPrice;
  final int? _maxPrice;
  final Set<ItemCondition> conditions;
  final Set<String> wilayas;
  final SortOrder sort;

  int get priceCeiling => CategoryCatalog.priceCeiling(categoryId, subcategoryId);

  /// The highest price shown on the slider; no limit when at the top of it.
  int get maxPrice => hasMaxPrice ? _maxPrice! : priceCeiling;
  bool get hasMaxPrice => _maxPrice != null && _maxPrice < priceCeiling;
  bool get hasPriceFilter => minPrice > 0 || hasMaxPrice;

  /// Filters the phone applies itself, on top of what the server knows.
  bool get hasDetails => subcategoryId != null || attributes.isNotEmpty;

  /// The attributes to filter by, for the category and section chosen.
  List<CategoryAttribute> get availableAttributes => categoryId == null
      ? const []
      : [for (final a in CategoryCatalog.of(categoryId!).attributesFor(subcategoryId)) if (a.filterable) a];

  /// Same query and filters (the sort order is not part of a search).
  bool sameSearchAs(SearchFilters o) =>
      query.trim().toLowerCase() == o.query.trim().toLowerCase() &&
      categoryId == o.categoryId &&
      subcategoryId == o.subcategoryId &&
      attributes.length == o.attributes.length &&
      attributes.entries.every((e) => setEquals(e.value, o.attributes[e.key])) &&
      minPrice == o.minPrice &&
      maxPrice == o.maxPrice &&
      conditions.length == o.conditions.length &&
      conditions.containsAll(o.conditions) &&
      wilayas.length == o.wilayas.length &&
      wilayas.containsAll(o.wilayas);

  /// Another category starts without a section or attribute filters.
  SearchFilters withCategory(String? id) => id == categoryId ? this : _fitted(id, null, const {});

  /// Another section keeps the attribute filters it also offers.
  SearchFilters withSubcategory(String? id) => _fitted(categoryId, id, attributes);

  /// Only [values] of attribute [key] (none: no filter on it).
  SearchFilters withAttribute(String key, Set<String> values) =>
      _fitted(categoryId, subcategoryId, {...attributes, key: values});

  /// Drops the values the category, the section or another filter does not
  /// offer (a phone model of a manufacturer that is not picked any more).
  SearchFilters _fitted(String? category, String? section, Map<String, Set<String>> wanted) {
    final base = SearchFilters(categoryId: category, subcategoryId: section);
    final kept = {for (final e in wanted.entries) if (e.value.isNotEmpty) e.key: e.value};
    final fitted = <String, Set<String>>{};
    for (final a in base.availableAttributes) {
      final values = kept[a.key];
      if (values == null) continue;
      final offered = {for (final o in a.filterOptions(kept)) o.en};
      final still = a.input == AttributeInput.text ? values : values.intersection(offered);
      if (still.isNotEmpty) fitted[a.key] = still;
    }
    return SearchFilters(
      query: query,
      categoryId: category,
      subcategoryId: section,
      attributes: Map.unmodifiable(fitted),
      minPrice: minPrice > base.priceCeiling ? 0 : minPrice,
      maxPrice: hasMaxPrice ? _maxPrice : null,
      conditions: conditions,
      wilayas: wilayas,
      sort: sort,
    );
  }

  SearchFilters copyWith({
    int? minPrice,
    int? maxPrice,
    bool clearPrice = false,
    Set<ItemCondition>? conditions,
    Set<String>? wilayas,
    SortOrder? sort,
  }) =>
      SearchFilters(
        query: query,
        categoryId: categoryId,
        subcategoryId: subcategoryId,
        attributes: attributes,
        minPrice: clearPrice ? 0 : minPrice ?? this.minPrice,
        maxPrice: clearPrice ? null : maxPrice ?? _maxPrice,
        conditions: conditions ?? this.conditions,
        wilayas: wilayas ?? this.wilayas,
        sort: sort ?? this.sort,
      );
}
