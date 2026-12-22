import 'reference_data.dart';

enum SortOrder { nearest, newest, priceLow, priceHigh }

/// The state of the search & filter controls.
class SearchFilters {
  const SearchFilters({
    this.query = '',
    this.categoryId,
    this.minPrice = 0,
    this.maxPrice = maxPriceLimit,
    this.conditions = const {},
    this.wilayas = const {},
    this.sort = SortOrder.nearest,
  });

  static const int maxPriceLimit = 60000;
  static const int priceStep = 500;

  final String query;

  /// null means "all categories".
  final String? categoryId;
  final int minPrice;
  final int maxPrice;
  final Set<ItemCondition> conditions;
  final Set<String> wilayas;
  final SortOrder sort;

  bool get hasPriceFilter => minPrice > 0 || maxPrice < maxPriceLimit;

  /// Same query and filters (the sort order is not part of a search).
  bool sameSearchAs(SearchFilters o) =>
      query.trim().toLowerCase() == o.query.trim().toLowerCase() &&
      categoryId == o.categoryId &&
      minPrice == o.minPrice &&
      maxPrice == o.maxPrice &&
      conditions.length == o.conditions.length &&
      conditions.containsAll(o.conditions) &&
      wilayas.length == o.wilayas.length &&
      wilayas.containsAll(o.wilayas);

  SearchFilters copyWith({
    String? query,
    String? categoryId,
    bool clearCategory = false,
    int? minPrice,
    int? maxPrice,
    Set<ItemCondition>? conditions,
    Set<String>? wilayas,
    SortOrder? sort,
  }) =>
      SearchFilters(
        query: query ?? this.query,
        categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
        minPrice: minPrice ?? this.minPrice,
        maxPrice: maxPrice ?? this.maxPrice,
        conditions: conditions ?? this.conditions,
        wilayas: wilayas ?? this.wilayas,
        sort: sort ?? this.sort,
      );
}
