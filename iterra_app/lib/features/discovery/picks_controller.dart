import 'package:flutter/foundation.dart';

import '../../data/mock/mock_curation.dart';
import '../../data/models/listing.dart';
import '../../data/models/recommendation.dart';
import '../../data/remote/api_exception.dart';
import '../../data/remote/iterra_api.dart';
import '../../data/remote/listing_dto.dart';
import '../../data/repositories/listing_repository.dart';
import '../../data/repositories/user_repository.dart';

/// "Picked for you": the pages of recommendations the backend calculated for
/// me, and what I answer to them. In the demo, its curated items.
class PicksController extends ChangeNotifier {
  PicksController(this._listings, [this._api]) {
    if (_api == null) _items = [for (final id in MockCuration.pickedForYou) Pick(id, PickReason.interests)];
    _listings.addListener(notifyListeners);
  }

  final ListingRepository _listings;
  final IterraApi? _api;

  static const _page = 20;

  List<Pick> _items = const [];
  String? _next;
  bool _loading = false;
  bool _loadingMore = false;
  bool _loaded = false;
  bool _supported = true;
  bool _personal = false;
  ApiException? _error;
  int _run = 0;
  bool _disposed = false;

  /// The items I can still ask for, in order: one that was sold, removed or
  /// whose seller I blocked meanwhile disappears at once.
  List<({Listing listing, PickReason? reason})> get items => [
        for (final p in _items)
          if (_listings.maybeById(p.listingId) case final l? when _api == null || l.isActive && l.sellerId != UserRepository.meId)
            (listing: l, reason: p.reason),
      ];

  /// The first page is on its way and there is nothing to show meanwhile.
  bool get loading => _loading && _items.isEmpty;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _next != null;

  /// Asked at least once, with an answer.
  bool get loaded => _loaded || _api == null;

  /// False with a backend from before the recommendations.
  bool get supported => _supported;

  /// False while little is known about me: then the items are popular, new
  /// or near.
  bool get personal => _personal;
  ApiException? get error => _error;

  /// The first page. [fresh]: calculated again now.
  Future<void> load({bool fresh = false}) async {
    if (_api == null) return;
    final run = ++_run;
    _loading = true;
    _loadingMore = false;
    _error = null;
    _notify();
    try {
      final page = await _api.recommendations(limit: _page, refresh: fresh);
      if (run != _run || _disposed) return;
      _items = _keep(page.items);
      _next = page.next;
      _personal = page.personal;
      _loaded = _supported = true;
    } on ApiException catch (e) {
      if (run != _run || _disposed) return;
      if (e.statusCode == 404 || e.statusCode == 405) {
        _supported = false;
      } else {
        _error = e;
      }
    }
    _loading = false;
    _notify();
  }

  Future<void> loadMore() async {
    final (api, next) = (_api, _next);
    if (api == null || next == null || _loading || _loadingMore) return;
    final run = _run;
    _loadingMore = true;
    _error = null;
    _notify();
    try {
      final page = await api.recommendations(cursor: next, limit: _page);
      if (run != _run || _disposed) return;
      final known = {for (final p in _items) p.listingId};
      _items = [..._items, for (final p in _keep(page.items)) if (!known.contains(p.listingId)) p];
      _next = page.next;
    } on ApiException catch (e) {
      if (run != _run || _disposed) return;
      // Calculated again meanwhile (on another phone, or after a while): the
      // rest of the old order no longer exists.
      if (e.code == 'feed_changed') {
        _loadingMore = false;
        return load();
      }
      _error = e;
    }
    _loadingMore = false;
    _notify();
  }

  List<Pick> _keep(List<({ListingDto listing, PickReason? reason})> items) {
    final listings = _listings.putAll([for (final e in items) e.listing]);
    return [for (final (i, l) in listings.indexed) Pick(l.id, items[i].reason)];
  }

  /// Tells the backend. "Not interested" takes the item away at once, and
  /// gives it back if the backend could not be told. Returns the failure.
  Future<ApiException?> answer(String listingId, PickFeedback feedback) async {
    final before = _items;
    if (feedback != PickFeedback.more) _items = [for (final p in _items) if (p.listingId != listingId) p];
    _notify();
    if (_api == null) return null;
    try {
      await _api.sendPickFeedback(ListingDto.serverId(listingId)!, feedback);
      return null;
    } on ApiException catch (e) {
      _items = before;
      _notify();
      return e;
    }
  }

  /// Takes the last answer back and shows the item again where it was.
  Future<void> undo(String listingId, {required int at, PickReason? reason}) async {
    if (_items.every((p) => p.listingId != listingId)) {
      _items = [..._items]..insert(at.clamp(0, _items.length), Pick(listingId, reason));
      _notify();
    }
    try {
      await _api?.withdrawPickFeedback(ListingDto.serverId(listingId)!);
    } on ApiException catch (e) {
      debugPrint('Iterra: feedback not withdrawn ($e)');
    }
  }

  int indexOf(String listingId) => _items.indexWhere((p) => p.listingId == listingId);

  /// Forgets what I saw, searched and answered, then starts again.
  Future<ApiException?> forgetHistory() async {
    if (_api == null) return null;
    try {
      await _api.forgetTaste();
    } on ApiException catch (e) {
      return e;
    }
    await load(fresh: true);
    return null;
  }

  /// Another person will use this phone.
  void clear() {
    _run++;
    _items = const [];
    _next = _error = null;
    _loading = _loadingMore = _loaded = _personal = false;
    _supported = true;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _listings.removeListener(notifyListeners);
    super.dispose();
  }
}
