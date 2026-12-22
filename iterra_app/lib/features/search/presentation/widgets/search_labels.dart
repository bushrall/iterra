import '../../../../core/l10n/app_strings.dart';
import '../../../../data/models/search_filters.dart';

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
