import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../mock/mock_curation.dart';
import '../mock/mock_listings.dart';
import '../../core/utils/app_clock.dart';
import '../models/listing.dart';
import '../models/new_listing.dart';
import '../models/recommendation.dart';
import '../models/search_filters.dart';
import '../models/stock.dart';
import '../models/variant.dart';
import '../remote/api_exception.dart';
import '../remote/account_dto.dart';
import '../remote/iterra_api.dart';
import '../remote/listing_api_service.dart';
import '../reference/category_catalog.dart';
import '../remote/listing_dto.dart';
import '../remote/stock_dto.dart';
import 'user_repository.dart';

/// The catalogue every screen reads. Notifies listeners when a listing is
/// published or changes status, so every screen showing it updates.
///
/// It holds the mock catalogue (still used by conversations, reservations and
/// handovers) and, when created with [ListingRepository.remote], the listings
/// of the Iterra backend: [fetchListings] and [publishListing] go through the
/// [ListingApiService] and merge the result here, so product details, search,
/// saved items and the seller's dashboard find backend listings by id too.
class ListingRepository extends ChangeNotifier {
  /// Offline catalogue only (tests and previews).
  ListingRepository([List<Listing>? seed])
      : _items = [...(seed ?? mockListings)],
        _api = null,
        _market = null,
        _people = null,
        _ids = AccountIds();

  /// Catalogue backed by the Iterra API, on top of the mock [seed].
  ListingRepository.remote({required ListingApiService this._api, List<Listing>? seed})
      : _items = [...(seed ?? mockListings)],
        _market = null,
        _people = null,
        _ids = AccountIds();

  /// The live app: only what the backend has. The sellers' cards that come
  /// with the listings go to [people].
  ListingRepository.live({
    required ListingApiService this._api,
    required IterraApi this._market,
    required UserRepository this._people,
    required this._ids,
  }) : _items = [];

  /// Most listings kept from the feed. Beyond it, searching asks the server.
  static const maxFeed = 500;
  static const _page = 100;

  final List<Listing> _items;
  final IterraApi? _market;
  final UserRepository? _people;
  final AccountIds _ids;

  /// Listings known from elsewhere (a chat, a reservation, my own items):
  /// they stay when the feed is loaded again without them.
  final Set<String> _kept = {};
  int _onSale = 0;
  final ListingApiService? _api;

  /// Ids of the listings that came from the backend.
  final Set<String> _remoteIds = {};

  /// True when this repository talks to the backend.
  bool get isRemote => _api != null;

  /// Everything on sale, also what is not loaded here.
  int get onSale => max(_onSale, _items.where((l) => l.isActive).length);

  /// True when the server may know matches that are not loaded here: the
  /// feed is limited, and other people publish all the time.
  bool get canAskServer => _market != null;

  DateTime? _feedAt;

  /// True when the feed was loaded more than [age] ago.
  bool isOlderThan(Duration age) => _feedAt != null && AppClock.now().difference(_feedAt!) > age;

  String get _myWilaya => _people?.me.wilayaId ?? '';
  List<Listing> _forMe() => _items.where((l) => l.isActive && l.sellerId != AccountIds.me).toList()..sort(_newestFirst);

  static int _newestFirst(Listing a, Listing b) => (b.publishedAt ?? DateTime(0)).compareTo(a.publishedAt ?? DateTime(0));

  /// The items most people saved (live app).
  List<Listing> mostSaved({int limit = 4}) {
    final items = _forMe().where((l) => l.savedCount > 0).toList();
    // Sorting is not stable: ties keep the newest first.
    items.sort((a, b) => a.savedCount == b.savedCount ? _newestFirst(a, b) : b.savedCount.compareTo(a.savedCount));
    return items.take(limit).toList();
  }

  /// Items in the [categories] and price range somebody chose (live app).
  List<Listing> matching({required Set<String> categories, required num from, required num to, int limit = 4}) =>
      _forMe().where((l) => categories.contains(l.categoryId) && l.price >= from && l.price <= to).take(limit).toList();

  /// Newest items of [wilayaId] (live app).
  List<Listing> inWilaya(String wilayaId) => _forMe().where((l) => l.wilayaId == wilayaId).toList();

  /// Backend listings currently in the catalogue, newest first.
  List<Listing> get remoteListings => _items.where((l) => _remoteIds.contains(l.id)).toList();

  List<Listing> get all => List.unmodifiable(_items);

  Listing byId(String id) =>
      _items.firstWhere((l) => l.id == id, orElse: () => _market != null || _items.isEmpty ? Listing.unknown(id) : _items.first);

  Listing? maybeById(String id) {
    for (final l in _items) {
      if (l.id == id) return l;
    }
    return null;
  }

  List<Listing> byIds(Iterable<String> ids) => [for (final id in ids) ?maybeById(id)];

  List<Listing> bySeller(String userId, {ListingStatus? status}) =>
      _items.where((l) => l.sellerId == userId && (status == null || l.status == status)).toList();

  /// The live app never offers a sold or removed item in a list. (The demo
  /// catalogue shows its sold items, with their label.)
  bool _listed(Listing l) => _market == null || l.isActive || l.isReserved;

  List<Listing> similarTo(Listing listing, {int limit = 6}) =>
      _items.where((l) => _listed(l) && l.categoryId == listing.categoryId && l.id != listing.id).take(limit).toList();

  /// The items comparable to [id], closest first, from the backend. In the
  /// demo, and with a backend that cannot compare: the same category.
  Future<SimilarItems> loadSimilar(String id, {int limit = 20, int offset = 0, bool sameSize = false}) async {
    final number = ListingDto.serverId(id);
    if (_market != null && number != null) {
      try {
        final page = await _market.similar(number, limit: limit, offset: offset, sameSize: sameSize);
        final listings = putAll([for (final i in page.items) i.listing]);
        return SimilarItems(
          items: [for (final (i, l) in listings.indexed) SimilarItem(l.id, page.items[i].tier)],
          total: page.total,
          hasSize: page.hasSize,
        );
      } on ApiException catch (e) {
        // "not_found" is about the item; without a code, about the address.
        if (e.statusCode != 404 || e.code == 'not_found') rethrow;
      }
    }
    final item = maybeById(id);
    if (item == null || offset > 0) return const SimilarItems();
    final items = [for (final l in similarTo(item)) SimilarItem(l.id, SimilarTier.related)];
    return SimilarItems(items: items, total: items.length);
  }

  List<Listing> underBudget([int limit = MockCuration.budgetLimit]) =>
      _items.where((l) => l.price <= limit && l.isActive).toList();

  List<Listing> nearby([int km = MockCuration.nearLimitKm]) =>
      _items.where((l) => l.distanceKm <= km && l.isActive).toList()..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

  /// Applies the search query, filters and sort order.
  List<Listing> search(SearchFilters f) {
    final words = f.query.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final r = _items.where((l) {
      if (!_listed(l)) return false;
      if (f.categoryId != null && l.categoryId != f.categoryId) return false;
      if (l.price < f.minPrice || (f.hasMaxPrice && l.price > f.maxPrice)) return false;
      if (f.conditions.isNotEmpty && !f.conditions.contains(l.condition)) return false;
      if (f.wilayas.isNotEmpty && !f.wilayas.contains(l.wilayaId)) return false;
      if (!CategoryCatalog.matches(l, subcategoryId: f.subcategoryId, attributes: f.attributes)) return false;
      if (words.isNotEmpty) {
        final details = [for (final a in l.attributes) '${a.value.en} ${a.value.fr} ${a.value.ar}'].join(' ');
        final hay = '${l.title.en} ${l.title.fr} ${l.title.ar} ${l.subtitle.en} ${l.subtitle.fr} ${l.subtitle.ar} $details'.toLowerCase();
        // Every word must match (a stem of 4+ letters is enough: "coats" → "coat").
        return words.every((w) => hay.contains(w) || (w.length > 4 && hay.contains(w.substring(0, w.length - 1))));
      }
      return true;
    }).toList();
    switch (f.sort) {
      case SortOrder.nearest when _market != null:
        // Distances are not known: my wilaya first, then the newest.
        final mine = _myWilaya;
        r.sort((a, b) {
          final near = (b.wilayaId == mine ? 1 : 0) - (a.wilayaId == mine ? 1 : 0);
          return near != 0 ? near : _newestFirst(a, b);
        });
      case SortOrder.newest when _market != null:
        r.sort(_newestFirst);
      case SortOrder.nearest:
        r.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      case SortOrder.newest:
        r.sort((a, b) => a.postedDaysAgo.compareTo(b.postedDaysAgo));
      case SortOrder.priceLow:
        r.sort((a, b) => a.price.compareTo(b.price));
      case SortOrder.priceHigh:
        r.sort((a, b) => b.price.compareTo(a.price));
    }
    return r;
  }

  int get nextCatalogueNo => _items.fold(0, (a, l) => l.catalogueNo > a ? l.catalogueNo : a) + 1;

  /// Loads the backend listings and replaces the previous backend copy in the
  /// catalogue. Throws an [ApiException] when the backend cannot be used.
  Future<List<Listing>> fetchListings() async {
    final fresh = [for (final d in await _fetchFeed()) _adopt(d)];
    _feedAt = AppClock.now();
    final freshIds = {for (final l in fresh) l.id};
    _items.removeWhere((l) => freshIds.contains(l.id) || (_remoteIds.contains(l.id) && !_kept.contains(l.id)));
    _remoteIds
      ..clear()
      ..addAll(fresh.map((l) => l.id));
    _items.insertAll(0, fresh);
    notifyListeners();
    return fresh;
  }

  Future<List<ListingDto>> _fetchFeed() async {
    final market = _market;
    if (market == null) return _requireApi().fetchListings();
    final all = <int, ListingDto>{};
    var offset = 0;
    do {
      final page = await market.listings(offset: offset, limit: _page);
      _onSale = page.total;
      // Keyed by number: an item published between two pages shifts them.
      all.addAll({for (final d in page.items) d.id: d});
      if (page.items.isEmpty) break;
      offset += page.items.length;
    } while (offset < _onSale && offset < maxFeed);
    return [...all.values];
  }

  /// The app model of a backend listing, with its seller's card kept.
  Listing _adopt(ListingDto dto) {
    final listing = dto.toListing(now: AppClock.now());
    if (_market == null) return listing;
    final seller = dto.seller;
    if (seller != null) _people?.put(seller);
    final number = int.tryParse(dto.sellerId);
    return number == null ? listing : listing.copyWith(sellerId: _ids.of(number));
  }

  /// Keeps a listing that came with something else (a chat, a reservation).
  Listing put(ListingDto dto) {
    final listing = _place(dto);
    notifyListeners();
    return listing;
  }

  /// Several at once, told once.
  List<Listing> putAll(Iterable<ListingDto> dtos) {
    final listings = [for (final d in dtos) _place(d)];
    if (listings.isNotEmpty) notifyListeners();
    return listings;
  }

  Listing _place(ListingDto dto) {
    final listing = _adopt(dto);
    _kept.add(listing.id);
    final i = _items.indexWhere((l) => l.id == listing.id);
    if (i < 0) {
      _items.add(listing);
    } else {
      _items[i] = listing;
    }
    return listing;
  }

  /// Loads one listing again. Null when it does not exist (any more).
  Future<Listing?> load(String id) async {
    final number = ListingDto.serverId(id);
    if (_market == null || number == null) return maybeById(id);
    try {
      return put(await _market.listing(number));
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      _items.removeWhere((l) => l.id == id);
      notifyListeners();
      return null;
    }
  }

  /// Loads everything [userId] sells and sold.
  Future<void> loadSeller(String userId) async {
    final number = _ids.numberOf(userId);
    if (_market == null || number == null) return;
    final items = userId == AccountIds.me ? await _market.myListings() : await _market.userListings(number);
    final ids = {for (final d in items) ListingDto.appId(d.id)};
    _items.removeWhere((l) => l.sellerId == userId && !ids.contains(l.id));
    items.forEach(put);
    notifyListeners();
  }

  /// Asks the server for matches; [search] then finds them too.
  Future<void> searchServer(SearchFilters filters) async {
    if (!canAskServer) return;
    // Sections and attributes are filtered on the phone: the server gives
    // the whole category, page by page, up to [maxFeed] items.
    var offset = 0;
    int total;
    do {
      final page = await _market!.listings(filters: filters, offset: offset, limit: _page);
      page.items.forEach(put);
      if (page.items.isEmpty) break;
      offset += page.items.length;
      total = page.total;
    } while (filters.hasDetails && offset < total && offset < maxFeed);
  }

  /// Changes my listing; [changes] uses the names of the API.
  Future<Listing> update(String id, Map<String, Object?> changes) async =>
      put(await _market!.updateListing(ListingDto.serverId(id)!, changes));

  /// The history of my stock; the listing itself is brought up to date.
  Future<List<StockMovement>> loadStock(String id) async => _putStock(await _market!.stock(ListingDto.serverId(id)!));

  /// Sets how many units are left for new buyers, see [IterraApi.changeStock].
  Future<List<StockMovement>> changeStock(String id, {required int available, required int expected, int? variantId}) async =>
      _putStock(await _market!.changeStock(ListingDto.serverId(id)!, available: available, expected: expected, variantId: variantId));

  /// Offers another size or color of my listing.
  Future<List<StockMovement>> addVariant(String id, VariantChoice choice, {required int quantity}) async =>
      _putStock(await _market!.addVariant(ListingDto.serverId(id)!, choice, quantity: quantity));

  List<StockMovement> _putStock(StockDto dto) {
    put(dto.listing);
    return dto.history;
  }

  /// Takes my listing down.
  Future<void> remove(String id) async {
    await _market!.removeListing(ListingDto.serverId(id)!);
    _items.removeWhere((l) => l.id == id);
    notifyListeners();
  }

  /// Forgets what [userId] sells: one of us blocked the other.
  void hideSeller(String userId) {
    if (userId == AccountIds.me) return;
    final gone = {for (final l in _items) if (l.sellerId == userId) l.id};
    if (gone.isEmpty) return;
    _kept.removeAll(gone);
    _remoteIds.removeAll(gone);
    _items.removeWhere((l) => gone.contains(l.id));
    notifyListeners();
  }

  /// Another account is signed in, or nobody: "mine" changes hands.
  void changeOwner(String? previousMe) {
    for (var i = 0; i < _items.length; i++) {
      final l = _items[i];
      if (l.sellerId == AccountIds.me && previousMe != null) _items[i] = l.copyWith(sellerId: previousMe);
    }
    final me = _ids.myNumber;
    if (me != null) {
      for (var i = 0; i < _items.length; i++) {
        if (_items[i].sellerId == 'u$me') _items[i] = _items[i].copyWith(sellerId: AccountIds.me);
      }
    }
    // What came from the previous account's chats is not for the next one.
    _items.removeWhere((l) => !_remoteIds.contains(l.id));
    _kept.clear();
    notifyListeners();
  }

  /// Sends [listing] to the backend and adds the stored version to the
  /// catalogue. Throws an [ApiException] when the backend refuses or fails.
  Future<Listing> publishListing(NewListing listing) async {
    final dto = await _requireApi().createListing(listing);
    final created = _adopt(dto);
    _items.removeWhere((l) => l.id == created.id);
    _items.insert(0, created);
    if (_market != null) _kept.add(created.id);
    _remoteIds.add(created.id);
    notifyListeners();
    return created;
  }

  ListingApiService _requireApi() =>
      _api ?? (throw StateError('This ListingRepository has no backend. Use ListingRepository.remote.'));

  void add(Listing listing) {
    _items.insert(0, listing);
    notifyListeners();
  }

  void setStatus(String id, ListingStatus status) {
    final i = _items.indexWhere((l) => l.id == id);
    if (i < 0 || _items[i].status == status) return;
    _items[i] = _items[i].copyWith(status: status);
    notifyListeners();
  }
}
