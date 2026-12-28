/// The backend versions of the small account features: saved items, the
/// transaction ledger, reviews, reports and the notification centre. Each
/// implements the interface of its demo version, which the screens use.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/l10n/localized_text.dart';
import '../../core/utils/app_clock.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/notification_item.dart';
import '../../data/models/transaction_record.dart';
import '../../data/remote/account_dto.dart';
import '../../data/remote/action_failures.dart';
import '../../data/remote/api_exception.dart';
import '../../data/remote/deal_dto.dart';
import '../../data/remote/iterra_api.dart';
import '../../data/remote/listing_dto.dart';
import '../../data/repositories/activity_repository.dart';
import '../../data/repositories/listing_repository.dart';
import '../../data/repositories/user_repository.dart';
import '../handover/presentation/controllers/review_controller.dart';
import '../notifications/domain/notification_mapper.dart';
import '../notifications/presentation/controllers/notifications_controller.dart';
import '../product/presentation/controllers/reports_controller.dart';
import '../profile/presentation/controllers/transactions_controller.dart';
import '../saved/presentation/controllers/favorites_controller.dart';

mixin _Alive on ChangeNotifier {
  bool _disposed = false;

  void changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Saved items. A heart changes at once and goes back when the backend
/// could not store it.
class LiveFavoritesController extends ChangeNotifier with _Alive implements FavoritesController {
  LiveFavoritesController(this._api, this._activity, this._listings, this._ids, this._failures);

  final IterraApi _api;
  final ActivityRepository _activity;
  final ListingRepository _listings;
  final AccountIds _ids;
  final ActionFailures _failures;

  /// Hearts whose last change is still on its way.
  final Map<String, Future<void>> _pending = {};

  @override
  Set<String> get ids => Set.unmodifiable(_activity.favouriteIds);
  @override
  bool isFavourite(String id) => _activity.favouriteIds.contains(id);

  Future<void> load() async {
    final account = _ids.myNumber;
    try {
      final items = await _api.favourites();
      if (account != _ids.myNumber) return;
      items.forEach(_listings.put);
      _activity.favouriteIds
        ..removeWhere((id) => !_pending.containsKey(id))
        ..addAll([for (final l in items) if (!_pending.containsKey(ListingDto.appId(l.id))) ListingDto.appId(l.id)]);
      changed();
    } on ApiException catch (e) {
      debugPrint('Iterra: saved items not refreshed ($e)');
    }
  }

  @override
  bool toggle(String id) {
    final saved = !_activity.favouriteIds.remove(id);
    if (saved) _activity.favouriteIds.add(id);
    changed();
    final previous = _pending[id] ?? Future.value();
    late final Future<void> write;
    write = previous.then((_) => _store(id, saved)).whenComplete(() {
      if (identical(_pending[id], write)) _pending.remove(id);
    });
    _pending[id] = write;
    return saved;
  }

  Future<void> _store(String id, bool saved) async {
    final number = ListingDto.serverId(id);
    if (number == null) return;
    try {
      await _api.setFavourite(number, saved);
    } on ApiException catch (e) {
      _failures.add(e);
      if (_activity.favouriteIds.contains(id) == saved) {
        saved ? _activity.favouriteIds.remove(id) : _activity.favouriteIds.add(id);
        changed();
      }
    }
  }
}

/// The ledger: my completed handovers, as buyer and as seller.
class LiveTransactionsController extends ChangeNotifier with _Alive implements TransactionsController {
  LiveTransactionsController(this._api, this._activity, this._listings, this._people, this._ids);

  final IterraApi _api;
  final ActivityRepository _activity;
  final ListingRepository _listings;
  final UserRepository _people;
  final AccountIds _ids;

  Future<void> load() async {
    final account = _ids.myNumber;
    try {
      final items = await _api.myHandovers();
      if (account != _ids.myNumber) return;
      _activity.transactions
        ..clear()
        ..addAll(items.map(_record));
      changed();
    } on ApiException catch (e) {
      debugPrint('Iterra: transactions not refreshed ($e)');
    }
  }

  TransactionRecord _record(HandoverDto h) {
    final sold = h.seller.id == _ids.myNumber;
    _people.put(sold ? h.buyer : h.seller);
    return TransactionRecord(
      recordNo: h.id,
      listingId: _listings.put(h.listing).id,
      sold: sold,
      date: Formatters.date(h.completedAt.toLocal()),
      amount: h.price,
      quantity: h.quantity,
      variant: h.variant,
      counterpartId: _ids.of(sold ? h.buyer.id : h.seller.id),
      rated: h.reviewedByMe,
    );
  }

  @override
  int get notListed => 0;
  @override
  List<TransactionRecord> get all => List.unmodifiable(_activity.transactions);
  @override
  int get count => _activity.transactions.length;
  @override
  TransactionRecord? latestFor(String listingId, {String? withPerson}) =>
      _activity.transactions.where((t) => t.listingId == listingId && (withPerson == null || t.counterpartId == withPerson)).firstOrNull;
  @override
  void add(TransactionRecord r) => throw UnsupportedError('The backend records transactions');
  @override
  void markRated(int recordNo) {
    final i = _activity.transactions.indexWhere((t) => t.recordNo == recordNo);
    if (i < 0) return;
    _activity.transactions[i] = _activity.transactions[i].markRated();
    changed();
  }
}

/// Reviews: the backend accepts one per person and completed handover.
class LiveReviewController extends ReviewController {
  LiveReviewController(super.users, super.transactions, this._api, this._people, this._ledger, this._failures);

  final IterraApi _api;
  final UserRepository _people;
  final TransactionsController _ledger;
  final ActionFailures _failures;
  bool _busy = false;

  @override
  bool get busy => _busy;
  @override
  bool get canPublish => super.canPublish && !_busy;

  @override
  Future<bool> publish({required String subjectId, required LocalizedText itemLabel, required int handoverNo, required String fallbackText}) async {
    if (!canPublish) return false;
    _busy = true;
    notifyListeners();
    final comment = text.trim().isEmpty ? fallbackText : text.trim();
    try {
      await _api.review(handoverNo, rating: stars, comment: comment);
    } on ApiException catch (e) {
      _busy = false;
      notifyListeners();
      _failures.add(e);
      if (e.code == 'already_reviewed') _ledger.markRated(handoverNo);
      return false;
    }
    _busy = false;
    _ledger.markRated(handoverNo);
    reset();
    unawaited(_people.load(subjectId).catchError((Object e) => debugPrint('Iterra: profile not refreshed ($e)')));
    return true;
  }
}

/// My reports to the moderators.
class LiveReportsController extends ChangeNotifier with _Alive implements ReportsController {
  LiveReportsController(this._api, this._ids, this._failures);

  final IterraApi _api;
  final AccountIds _ids;
  final ActionFailures _failures;
  final List<ReportRecord> _items = [];

  Future<void> load() async {
    final account = _ids.myNumber;
    try {
      final items = await _api.myReports();
      if (account != _ids.myNumber) return;
      _items
        ..clear()
        ..addAll(items.map(_record));
      changed();
    } on ApiException catch (e) {
      debugPrint('Iterra: reports not refreshed ($e)');
    }
  }

  ReportRecord _record(ReportDto r) {
    return ReportRecord(
      id: 'RPT-${r.id.toString().padLeft(4, '0')}',
      reason: r.reason,
      target: ReportTarget.values.asNameMap()[r.target] ?? ReportTarget.listing,
      at: r.createdAt.toLocal(),
      listingId: r.listingId == null ? null : ListingDto.appId(r.listingId!),
      userId: r.userId == null ? null : _ids.of(r.userId!),
      details: r.details,
      status: r.status,
      alreadyReported: r.alreadyReported,
    );
  }

  @override
  List<ReportRecord> get all => List.unmodifiable(_items);
  @override
  ReportRecord? get latest => _items.firstOrNull;

  @override
  Future<ReportRecord?> submit({
    required String reason,
    required ReportTarget target,
    String? listingId,
    String? userId,
    String? conversationId,
    String details = '',
  }) async {
    final sent = await _failures.guard(() => _api.report(
          target: target.name,
          reason: reason,
          listingId: listingId == null ? null : ListingDto.serverId(listingId),
          userId: userId == null ? null : _ids.numberOf(userId),
          conversationId: conversationId == null ? null : int.tryParse(conversationId.replaceFirst('c', '')),
          details: details.trim(),
        ));
    if (sent == null) return null;
    final record = _record(sent);
    _items
      ..removeWhere((r) => r.id == record.id)
      ..insert(0, record);
    changed();
    return record;
  }

  void clear() {
    _items.clear();
    changed();
  }
}

/// The notification centre, written by the events on the backend.
class LiveNotificationsController extends ChangeNotifier with _Alive implements NotificationsController {
  LiveNotificationsController(this._api, this._activity, this._listings, this._ids);

  final IterraApi _api;
  final ActivityRepository _activity;
  final ListingRepository _listings;
  final AccountIds _ids;
  NotificationKind? _filter;

  @override
  NotificationKind? get filter => _filter;
  @override
  int get unreadCount => _activity.notifications.where((n) => n.unread).length;

  @override
  List<NotificationItem> inGroup(NotificationGroup g) =>
      _activity.notifications.where((n) => n.group == g && (_filter == null || n.kind == _filter)).toList();

  @override
  Future<void> refresh() async {
    final account = _ids.myNumber;
    if (account == null) return;
    try {
      final items = await _api.notifications();
      if (account != _ids.myNumber) return;
      _activity.notifications
        ..clear()
        ..addAll([for (final n in items) ?notificationItem(n, now: AppClock.now())]);
      changed();
      // Their pictures: an item may not be in the feed any more.
      for (final id in {for (final n in _activity.notifications) if (_listings.maybeById(n.listingId) == null) n.listingId}.take(20)) {
        unawaited(_listings.load(id).then((_) {}, onError: (Object e) => debugPrint('Iterra: $id not loaded ($e)')));
      }
    } on ApiException catch (e) {
      debugPrint('Iterra: notifications not refreshed ($e)');
    }
  }

  @override
  void setFilter(NotificationKind? k) {
    _filter = k;
    changed();
  }

  @override
  void markRead(String id) {
    final i = _activity.notifications.indexWhere((n) => n.id == id);
    if (i < 0 || !_activity.notifications[i].unread) return;
    _activity.notifications[i] = _activity.notifications[i].read();
    changed();
    _tell([?int.tryParse(id)]);
  }

  @override
  void markAllRead() {
    if (unreadCount == 0) return;
    for (var i = 0; i < _activity.notifications.length; i++) {
      _activity.notifications[i] = _activity.notifications[i].read();
    }
    changed();
    _tell(null);
  }

  /// A lost "read" mark comes back with the next refresh: nothing to undo.
  void _tell(List<int>? ids) =>
      unawaited(_api.markNotificationsRead(ids).catchError((Object e) => debugPrint('Iterra: read mark not stored ($e)')));
}
