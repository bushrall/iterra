import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_clock.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/reference_data.dart';
import '../../../../data/models/saved_search.dart';
import '../../../../data/models/search_filters.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../data/repositories/activity_repository.dart';
import '../../../../data/repositories/listing_repository.dart';

/// Search query, filters, sort, recent queries and saved searches.
/// Results come from the [ListingRepository]; when it does not hold the whole
/// catalogue, the server is asked for further matches.
class ListingSearchController extends ChangeNotifier {
  ListingSearchController(this._listings, this._activity) {
    _listings.addListener(notifyListeners);
  }

  final ListingRepository _listings;
  final ActivityRepository _activity;
  SearchFilters _filters = const SearchFilters();

  SearchFilters get filters => _filters;
  List<String> get recentQueries => List.unmodifiable(_activity.recentQueries);
  List<SavedSearch> get savedSearches => List.unmodifiable(_activity.savedSearches);

  List<Listing> get results => _listings.search(_filters);

  /// Number of results the given filters would produce (live count in the sheet).
  int countFor(SearchFilters f) => _listings.search(f).length;

  void setFilters(SearchFilters f) {
    _filters = f;
    _changed();
  }

  Timer? _ask;

  /// Told where a search ended up (for the recommendations).
  void Function(SearchFilters filters)? onSearched;

  void _changed() {
    notifyListeners();
    // Moving a slider changes the filters many times in a row.
    _ask?.cancel();
    if (!_listings.canAskServer) return;
    _ask = Timer(const Duration(milliseconds: 350), () async {
      onSearched?.call(_filters);
      try {
        await _listings.searchServer(_filters);
      } on ApiException catch (e) {
        debugPrint('Iterra: search shows the loaded items only ($e)');
      }
    });
  }

  /// Items published since [saved] was last opened.
  int newMatches(SavedSearch saved) {
    final seen = saved.seenAt;
    if (seen == null) return saved.newMatches;
    return _listings.search(saved.filters).where((l) => l.publishedAt?.isAfter(seen) ?? false).length;
  }

  /// What is kept on the phone.
  Map<String, Object?> toJson() => {
        'recent': [..._activity.recentQueries],
        'saved': [for (final s in _activity.savedSearches) s.toJson()],
      };

  void restore(Map<String, dynamic> json) {
    _activity.recentQueries
      ..clear()
      ..addAll([for (final q in json['recent'] as List? ?? const []) q as String]);
    _activity.savedSearches
      ..clear()
      ..addAll([for (final s in json['saved'] as List? ?? const []) SavedSearch.fromJson(s as Map<String, dynamic>)]);
    notifyListeners();
  }

  void clearAll() {
    _filters = const SearchFilters();
    _activity.recentQueries.clear();
    _activity.savedSearches.clear();
    notifyListeners();
  }

  /// A fresh search for [query] (keeps the sort order, and the wilaya: it
  /// says where the person can go, whatever they look for).
  void searchFor(String query) {
    final q = query.trim();
    _filters = SearchFilters(query: q, wilayas: _filters.wilayas, sort: _filters.sort);
    _remember(q);
    _changed();
  }

  /// Re-runs a saved search with all of its filters (keeps sort order).
  void runSaved(SavedSearch saved) {
    _filters = saved.filters.copyWith(sort: _filters.sort);
    _remember(saved.filters.query);
    final i = _activity.savedSearches.indexWhere((s) => s.id == saved.id);
    if (i >= 0 && saved.seenAt != null) _activity.savedSearches[i] = saved.copyWith(seenAt: AppClock.now());
    _changed();
  }

  void _remember(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return;
    _activity.recentQueries
      ..remove(q)
      ..insert(0, q);
    if (_activity.recentQueries.length > 5) _activity.recentQueries.removeLast();
  }

  /// True when the current search is already saved.
  bool get currentIsSaved => _activity.savedSearches.any((s) => s.filters.sameSearchAs(_filters));

  /// Browse one category, or one of its sections (from chips, categories index, bento).
  void browseCategory(String? categoryId, {String? subcategoryId}) {
    _filters = SearchFilters(categoryId: categoryId, subcategoryId: subcategoryId, wilayas: _filters.wilayas, sort: _filters.sort);
    _changed();
  }

  void setSort(SortOrder s) => setFilters(_filters.copyWith(sort: s));

  void clearCategory() => setFilters(_filters.withCategory(null));
  void clearPrice() => setFilters(_filters.copyWith(clearPrice: true));
  void setSubcategory(String? id) => setFilters(_filters.withSubcategory(id));
  void removeAttribute(String key, String value) => setFilters(_filters.withAttribute(key, {...?_filters.attributes[key]}..remove(value)));
  void removeCondition(ItemCondition c) => setFilters(_filters.copyWith(conditions: {..._filters.conditions}..remove(c)));
  void removeWilaya(String id) => setFilters(_filters.copyWith(wilayas: {..._filters.wilayas}..remove(id)));

  void resetFilters() => setFilters(SearchFilters(sort: _filters.sort));

  void clearRecent() {
    _activity.recentQueries.clear();
    notifyListeners();
  }

  /// Saves the current search (query and filters) with alerts on.
  /// Returns false when the same search was already saved.
  bool saveCurrentSearch({required String label, required String summary}) {
    if (currentIsSaved) return false;
    _activity.savedSearches.insert(
      0,
      SavedSearch(id: 'ss${DateTime.now().microsecondsSinceEpoch}', query: label, summary: summary, filters: _filters, seenAt: AppClock.now()),
    );
    notifyListeners();
    return true;
  }

  void toggleAlerts(String id) {
    final i = _activity.savedSearches.indexWhere((s) => s.id == id);
    if (i < 0) return;
    _activity.savedSearches[i] = _activity.savedSearches[i].copyWith(alertsOn: !_activity.savedSearches[i].alertsOn);
    notifyListeners();
  }

  void deleteSavedSearch(String id) {
    _activity.savedSearches.removeWhere((s) => s.id == id);
    notifyListeners();
  }

  @override
  void dispose() {
    _ask?.cancel();
    _listings.removeListener(notifyListeners);
    super.dispose();
  }
}
