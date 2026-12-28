import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/search_filters.dart';
import '../../data/reference/category_catalog.dart';
import '../../data/remote/api_exception.dart';
import '../../data/remote/iterra_api.dart';
import '../../data/remote/listing_dto.dart';

/// Collects what I look at and search, for my own recommendations, and sends
/// it in small batches: one request now and then instead of one per item.
/// Losing a batch only makes the recommendations a little less precise, so
/// nothing is kept on the phone and nobody is told about a failure.
class TasteLog {
  TasteLog(this._api, {this.every = const Duration(seconds: 30)});

  final IterraApi _api;
  final Duration every;

  static const _maxListings = 100;
  static const _maxSearches = 20;

  /// Typing and moving filters refine one search: only where it ends counts.
  static const _sameSearch = Duration(seconds: 6);

  /// Longer than this, the phone was put down.
  static const _longestVisit = Duration(minutes: 5);

  final Map<int, ({int shown, int opened, int seconds})> _listings = {};
  final List<Map<String, Object?>> _searches = [];

  /// Counted once for each launch: scrolling up and down is not interest.
  final Set<int> _shown = {};
  DateTime? _searchedAt;
  Timer? _timer;
  bool _active = false;
  bool _unsupported = false;

  /// Nobody signed in: nothing is collected.
  set active(bool value) {
    _active = value;
    _unsupported = false;
    if (!value) _clear();
  }

  void _clear() {
    _timer?.cancel();
    _timer = null;
    _listings.clear();
    _searches.clear();
    _shown.clear();
    _searchedAt = null;
  }

  void shown(String listingId) {
    final id = ListingDto.serverId(listingId);
    if (id != null && _shown.add(id)) _add(id, shown: 1);
  }

  void opened(String listingId) => _add(ListingDto.serverId(listingId), opened: 1);

  void stayed(String listingId, Duration time) {
    final seconds = (time > _longestVisit ? _longestVisit : time).inSeconds;
    if (seconds > 1) _add(ListingDto.serverId(listingId), seconds: seconds);
  }

  void searched(SearchFilters f) {
    if (!_active || _unsupported) return;
    final section = f.categoryId == null ? null : CategoryCatalog.of(f.categoryId!).subcategory(f.subcategoryId)?.label.en;
    final text = f.query.trim();
    if (text.isEmpty && f.categoryId == null && f.wilayas.isEmpty && !f.hasPriceFilter) return;
    final now = DateTime.now();
    if (_searches.isNotEmpty && _searchedAt != null && now.difference(_searchedAt!) < _sameSearch) _searches.removeLast();
    _searchedAt = now;
    if (_searches.length == _maxSearches) _searches.removeAt(0);
    _searches.add({
      'text': text.length > 100 ? text.substring(0, 100) : text,
      'category_id': f.categoryId,
      'section': section,
      'wilaya_ids': [...f.wilayas],
      'min_price': f.minPrice > 0 ? f.minPrice : null,
      'max_price': f.hasMaxPrice ? f.maxPrice : null,
    });
    _later();
  }

  void _add(int? id, {int shown = 0, int opened = 0, int seconds = 0}) {
    if (id == null || !_active || _unsupported) return;
    final was = _listings[id] ?? (shown: 0, opened: 0, seconds: 0);
    if (_listings.length >= _maxListings && !_listings.containsKey(id)) return;
    _listings[id] = (
      shown: (was.shown + shown).clamp(0, 100),
      opened: (was.opened + opened).clamp(0, 100),
      seconds: (was.seconds + seconds).clamp(0, 3600),
    );
    _later();
  }

  void _later() {
    if (_listings.length > _maxListings * .6) {
      unawaited(flush());
    } else {
      _timer ??= Timer(every, flush);
    }
  }

  /// Sends what is waiting (also when the app leaves the screen).
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    if (!_active || _unsupported || (_listings.isEmpty && _searches.isEmpty)) return;
    final listings = [
      for (final MapEntry(:key, value: v) in _listings.entries) {'listing_id': key, 'shown': v.shown, 'opened': v.opened, 'seconds': v.seconds},
    ];
    final searches = [..._searches];
    _listings.clear();
    _searches.clear();
    try {
      await _api.sendActivity(listings: listings, searches: searches);
    } on ApiException catch (e) {
      // A backend from before the recommendations: do not ask again.
      if (e.statusCode == 404 || e.statusCode == 405) _unsupported = true;
      debugPrint('Iterra: activity not sent ($e)');
    }
  }

  void dispose() => _clear();
}
