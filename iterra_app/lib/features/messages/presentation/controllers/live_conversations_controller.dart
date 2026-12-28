import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/models/variant.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/reservation.dart';
import '../../../../data/photos/photo_issue.dart';
import '../../../../data/photos/photo_picker.dart';
import '../../../../data/remote/account_dto.dart';
import '../../../../data/remote/action_failures.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../data/remote/deal_dto.dart';
import '../../../../data/remote/image_upload_api.dart';
import '../../../../data/remote/iterra_api.dart';
import '../../../../data/remote/listing_dto.dart';
import '../../../../data/repositories/activity_repository.dart';
import '../../../../data/repositories/conversation_repository.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../domain/chat_texts.dart';
import '../../domain/conversation_mapper.dart';
import 'conversations_controller.dart';

/// A message of mine that the backend has not confirmed yet.
class _Outgoing {
  _Outgoing({required this.clientId, required this.time, this.text, this.photoPath});

  /// Sent with the message, so trying again never posts it twice.
  final String clientId;
  final String time;
  final String? text;
  final String? photoPath;

  /// Address of the photo once it is uploaded.
  String? photoUrl;
  bool failed = false;

  ChatMessage get message {
    final delivery = failed ? Delivery.failed : Delivery.sending;
    return text != null
        ? TextMessage(incoming: false, text: LocalizedText.all(text!), time: time, delivery: delivery, clientId: clientId)
        : PhotoMessage(incoming: false, filePath: photoPath, time: time, delivery: delivery, clientId: clientId);
  }
}

/// Chat and deals on the backend.
///
/// The backend answers every action with the state of the deal, which this
/// controller copies into the repositories: nothing is decided here. While a
/// conversation is open it asks for news every few seconds; the inbox is
/// refreshed less often, and at once when a push notification arrives.
class LiveConversationsController extends ConversationsController {
  LiveConversationsController(
    this._conversations,
    this._catalogue,
    this._activity, {
    required this._api,
    required this._ids,
    required this._people,
    required this._failures,
    this._uploader,
    PhotoPicker? picker,
    this.chatInterval = const Duration(seconds: 4),
  })  : _photoPicker = picker,
        super(_conversations, _catalogue, _activity, blocked: const []);

  final ConversationRepository _conversations;
  final ListingRepository _catalogue;
  final ActivityRepository _activity;
  final IterraApi _api;
  final AccountIds _ids;
  final UserRepository _people;
  final ActionFailures _failures;
  final ImageUploadApi? _uploader;
  final PhotoPicker? _photoPicker;

  /// How often an open conversation asks for news.
  final Duration chatInterval;

  /// Called when somebody became invisible to me, or visible again: a block
  /// was made or lifted, by me or by them.
  void Function()? onVisibilityChanged;

  static final _random = Random.secure();

  final Map<String, ConversationDto> _deals = {};
  final Map<String, SplayTreeMap<int, MessageDto>> _history = {};

  /// Last message received by [refresh]: news is asked from here. The
  /// answers to my own messages do not move it, because somebody else may
  /// have written just before.
  final Map<String, int> _cursor = {};

  /// Conversations whose first message is known.
  final Set<String> _complete = {};
  final Map<String, List<_Outgoing>> _outbox = {};

  /// Threads opened from an item page and not on the server yet: it learns
  /// about them with the first message or offer.
  final Map<String, Conversation> _started = {};
  final Map<String, String> _startedAs = {};

  final Set<String> _loading = {};
  final Set<String> _refreshing = {};

  /// Conversations whose first load failed.
  final Set<String> _unread = {};
  final Set<String> _busy = {};
  final Map<String, int> _watchers = {};
  final Set<String> _blockedIds = {};

  /// Revision up to which edited and deleted messages are known here.
  final Map<String, int> _revisions = {};

  /// The conversations of the last inbox the server sent.
  final Set<String> _listed = {};
  List<Reservation> _pending = const [];
  List<Reservation> _past = const [];
  List<Reservation> _requests = const [];
  Timer? _poll;
  bool _active = true;
  bool _inboxFailed = false;
  bool _inboxLoading = false;
  bool _disposed = false;
  int _generation = 0;

  static String idOf(int number) => 'c$number';
  static int? numberOf(String id) => id.startsWith('c') ? int.tryParse(id.substring(1)) : null;

  String _resolve(String id) => _startedAs[id] ?? id;
  int get _me => _ids.myNumber ?? 0;

  // ── reading ──
  @override
  bool exists(String id) => _started.containsKey(id) || super.exists(_resolve(id));

  @override
  Conversation conversation(String id) => _conversations.byId(_resolve(id)) ?? _started[id] ?? _unknown(id);

  static Conversation _unknown(String id) =>
      Conversation(id: id, userId: '', listingId: '', role: ConversationRole.buying, lastMessage: ChatTexts.newConversation, time: '');

  @override
  List<ChatMessage> messages(String id) {
    final key = _resolve(id);
    if (_conversations.byId(key) == null) {
      return [const SystemNote(ChatTexts.safetyNote), for (final o in _outbox[key] ?? const <_Outgoing>[]) o.message];
    }
    return super.messages(key);
  }

  ConversationDto? deal(String id) => _deals[_resolve(id)];

  @override
  bool isLoading(String id) => _loading.contains(_resolve(id));
  @override
  bool loadFailed(String id) => _unread.contains(_resolve(id));
  @override
  Future<void> watchAgain(String id) => refresh(id);
  @override
  bool isBusy(String id) => _busy.contains(_resolve(id));
  @override
  bool get inboxFailed => _inboxFailed && _conversations.conversations.isEmpty;
  @override
  bool get inboxLoading => _inboxLoading && _conversations.conversations.isEmpty;

  /// Over: the item is sold out or taken down, or our handover is done and
  /// nothing is left to buy.
  @override
  bool isClosed(String id) {
    final d = deal(id);
    return d != null &&
        switch (d.listing.status) {
          ListingStatus.sold || ListingStatus.removed => true,
          ListingStatus.reserved => d.completedHandoverId != null,
          ListingStatus.active => false,
        };
  }

  @override
  bool isCompleted(String id) => deal(id)?.completedHandoverId != null;

  @override
  int stageOf(String id) => deal(id)?.completedHandoverId != null ? 3 : (meetingAgreed(id) ? 2 : (hasReservation(id) ? 1 : 0));

  @override
  bool hasReservation(String id) => deal(id)?.activeReservation != null;

  @override
  bool meetingAgreed(String id) {
    final d = deal(id);
    final r = d?.activeReservation;
    return r != null && d!.meetings.any((m) => m.reservationId == r.id && m.status == 'agreed');
  }

  @override
  MeetingMessage? agreedMeeting(String id) {
    final d = deal(id);
    final meeting = d?.meetings.where((m) => m.reservationId == d.activeReservation?.id && m.status == 'agreed').lastOrNull;
    return meeting == null
        ? null
        : MeetingMessage(place: meeting.place, at: meeting.startsAt.toLocal(), status: MeetingStatus.agreed, incoming: meeting.proposerId != _me, serverId: meeting.id);
  }

  @override
  int? agreedPrice(String id) => deal(id)?.activeReservation?.price ?? deal(id)?.agreedPrice;
  @override
  bool canSuggestMeeting(String id) => hasReservation(id);
  @override
  bool get freeMeetingPlaces => true;
  @override
  bool canCancelReservation(String id) => hasReservation(id);
  @override
  bool isRequested(String id) => deal(id)?.pendingReservation != null;

  @override
  DateTime? holdEndFor(String listingId) {
    for (final d in _deals.values) {
      if (ListingDto.appId(d.listing.id) == listingId && d.activeReservation != null) return d.activeReservation!.expiresAt.toLocal();
    }
    return null;
  }

  // ── loading ──
  /// Loads the inbox, my reservations and the people I blocked.
  Future<void> load() async {
    await Future.wait([refreshInbox(), refreshReservations(), _loadBlocked()]);
  }

  @override
  Future<void> refreshInbox() async {
    if (_inboxLoading || _ids.myNumber == null) return;
    final generation = _generation;
    _inboxLoading = true;
    _notify();
    try {
      final all = await _api.conversations();
      if (generation != _generation) return;
      final ids = {for (final d in all) idOf(d.id)};
      // Only what the server listed before can have left: a conversation
      // without a message is not in the inbox yet.
      final gone = _conversations.conversations.where((c) => _listed.contains(c.id) && !ids.contains(c.id)).toList();
      _listed
        ..clear()
        ..addAll(ids);
      for (final c in gone) {
        _forget(c.id);
        unawaited(_checkPerson(c.userId));
      }
      all.forEach(_apply);
      _inboxFailed = false;
    } on ApiException catch (e) {
      debugPrint('Iterra: inbox not refreshed ($e)');
      _inboxFailed = true;
    } finally {
      _inboxLoading = false;
      _notify();
    }
  }

  /// A conversation left my inbox without me: I deleted it on another phone,
  /// or one of us blocked the other. Then nothing of theirs is shown.
  Future<void> _checkPerson(String userId) async {
    final number = _ids.numberOf(userId);
    if (number == null) return;
    final generation = _generation;
    try {
      await _api.user(number);
    } on ApiException catch (e) {
      if (e.statusCode != 404 || generation != _generation) return;
      _catalogue.hideSeller(userId);
      onVisibilityChanged?.call();
    }
  }

  @override
  List<Reservation> get reservationRequests => _requests;
  @override
  List<Reservation> get pendingReservations => _pending;
  @override
  List<Reservation> get pastReservations => _past;

  /// Whichever answer was asked for last wins: an older one says less.
  int _reservationLoads = 0;

  /// What I asked for as a buyer, and what buyers ask me for as a seller.
  @override
  Future<void> refreshReservations() async {
    if (_ids.myNumber == null) return;
    final generation = _generation;
    final load = ++_reservationLoads;
    try {
      final (mine, requests) = await (_api.myReservations(), _api.reservationRequests()).wait;
      if (generation != _generation || load != _reservationLoads) return;
      final bought = [for (final r in mine) _reservation(r)];
      _activity.reservations
        ..clear()
        ..addAll(bought.where((r) => r.status == ReservationStatus.confirmed));
      _pending = [...bought.where((r) => r.status == ReservationStatus.pending)];
      _past = [...bought.where((r) => !r.status.isOpen)];
      _requests = [for (final r in requests) _reservation(r)];
      _notify();
    } on ParallelWaitError catch (e) {
      debugPrint('Iterra: reservations not refreshed ($e)');
    }
  }

  Reservation _reservation(ReservationDto r) {
    if (r.listing case final listing?) _catalogue.put(listing);
    return Reservation(
      listingId: ListingDto.appId(r.listingId),
      conversationId: idOf(r.conversationId),
      heldUntil: r.expiresAt.toLocal(),
      code: 'R-${r.id.toString().padLeft(4, '0')}',
      meetingAgreed: r.meeting != null,
      status: r.state,
      price: r.price,
      quantity: r.quantity,
      variant: r.variant,
      serverId: r.id,
      buyerId: r.buyer == null ? null : _people.put(r.buyer!),
      requestedAt: r.createdAt?.toLocal(),
      closedByMe: r.cancelledById == _me,
    );
  }

  Future<void> _loadBlocked() async {
    if (_ids.myNumber == null) return;
    final generation = _generation;
    try {
      final all = await _api.blockedUsers();
      if (generation != _generation) return;
      _blockedIds
        ..clear()
        ..addAll(all.map(_people.put));
      _notify();
    } on ApiException catch (e) {
      debugPrint('Iterra: blocked people not refreshed ($e)');
    }
  }

  /// Reads the news of one conversation (everything, the first time).
  Future<void> refresh(String id) async {
    final key = _resolve(id);
    final number = numberOf(key);
    if (number == null || _ids.myNumber == null || !_refreshing.add(key)) return;
    final generation = _generation;
    final cursor = _cursor[key];
    if (cursor == null) {
      _loading.add(key);
      _notify();
    }
    try {
      final snapshot = await _api.conversation(number, afterId: cursor, afterRevision: cursor == null ? null : _revisions[key]);
      // Forgotten while the answer was on its way: it is only a part.
      if (generation != _generation || _cursor[key] != cursor) return;
      _revisions[key] = snapshot.conversation.revision;
      _unread.remove(key);
      _cursor[key] = snapshot.messages.isEmpty ? cursor ?? 0 : snapshot.messages.last.id;
      if (cursor == null && !snapshot.hasOlder) _complete.add(key);
      _receive(snapshot);
      _markReadOnServer(key);
    } on ApiException catch (e) {
      if (generation != _generation) return;
      if (e.statusCode == 404) {
        final person = _deals[key]?.other;
        _forget(key);
        if (person != null) unawaited(_checkPerson(_ids.of(person.id)));
      } else {
        if (cursor == null) _unread.add(key);
        debugPrint('Iterra: conversation not refreshed ($e)');
      }
    } finally {
      _refreshing.remove(key);
      _loading.remove(key);
      _notify();
    }
  }

  @override
  bool hasOlder(String id) => _cursor.containsKey(_resolve(id)) && !_complete.contains(_resolve(id));

  @override
  Future<void> loadOlder(String id) async {
    final key = _resolve(id);
    final first = _history[key]?.firstKey();
    if (first == null || !hasOlder(id) || !_refreshing.add('$key<')) return;
    final generation = _generation;
    final snapshot = await _failures.guard(() => _api.conversation(numberOf(key)!, beforeId: first));
    _refreshing.remove('$key<');
    if (snapshot == null || generation != _generation) return;
    if (!snapshot.hasOlder) _complete.add(key);
    _receive(snapshot);
  }

  void _forget(String key) {
    _conversations.conversations.removeWhere((c) => c.id == key);
    _conversations.messages.remove(key);
    _deals.remove(key);
    _history.remove(key);
    _cursor.remove(key);
    _revisions.remove(key);
    _readUpTo.remove(key);
    _complete.remove(key);
  }

  void _receive(SnapshotDto snapshot) {
    final key = idOf(snapshot.conversation.id);
    final history = _history[key] ??= SplayTreeMap();
    for (final m in snapshot.messages) {
      history[m.id] = m;
      if (m.senderId == _me && m.clientId != null) _outbox[key]?.removeWhere((o) => o.clientId == m.clientId);
    }
    // Edited or deleted; what was not loaded comes in its new form anyway.
    for (final m in snapshot.changed) {
      if (history.containsKey(m.id)) history[m.id] = m;
    }
    _apply(snapshot.conversation);
    _notify();
  }

  void _apply(ConversationDto dto) {
    final key = idOf(dto.id);
    final before = _deals[key];
    _deals[key] = dto;
    // The other person asked, answered or cancelled: the lists follow.
    if (before != null && _standing(before) != _standing(dto)) unawaited(refreshReservations());
    _catalogue.put(dto.listing);
    final mapper = ConversationMapper(dto, _me);
    final c = Conversation(
      id: key,
      userId: _people.put(dto.other),
      listingId: ListingDto.appId(dto.listing.id),
      role: mapper.buying ? ConversationRole.buying : ConversationRole.selling,
      lastMessage: mapper.preview,
      time: mapper.time,
      // What is on the screen is read, even before the server knows.
      unread: _watchers.containsKey(key) && _active ? 0 : dto.unreadCount,
      state: mapper.state,
      pinned: dto.pinned,
      flagged: dto.flagged,
    );
    final all = _conversations.conversations;
    final at = all.indexWhere((x) => x.id == key);
    at < 0 ? all.add(c) : all[at] = c;
    all.sort((a, b) => (_deals[b.id]?.updatedAt ?? DateTime(0)).compareTo(_deals[a.id]?.updatedAt ?? DateTime(0)));
    _draw(key);
  }

  static String _standing(ConversationDto d) => [for (final r in d.reservations) '${r.id}${r.status}'].join(',');

  void _draw(String key) {
    final dto = _deals[key];
    if (dto == null) return;
    _conversations.messages[key] = ConversationMapper(dto, _me).messages(
      _history[key]?.values ?? const [],
      complete: _complete.contains(key),
      outbox: [for (final o in _outbox[key] ?? const <_Outgoing>[]) o.message],
    );
  }

  // ── following an open conversation ──
  @override
  void watch(String id) {
    final key = _resolve(id);
    _watchers[key] = (_watchers[key] ?? 0) + 1;
    unawaited(refresh(key));
    _schedule();
  }

  @override
  void unwatch(String id) {
    final key = _resolve(id);
    final left = (_watchers[key] ?? 1) - 1;
    left <= 0 ? _watchers.remove(key) : _watchers[key] = left;
    // A thread that got its number while it was open is counted under both.
    if (key != id) _watchers.remove(id);
    _schedule();
  }

  /// Whether a screen shows conversation [id] now.
  bool isOpen(String id) => _watchers.containsKey(_resolve(id));

  /// Reads the news of the conversation on the screen at once.
  void refreshOpen() => _watchers.keys.toList().forEach(refresh);

  /// False while the app is in the background: nothing is asked then.
  set active(bool value) {
    if (value == _active) return;
    _active = value;
    if (value) refreshOpen();
    _schedule();
  }

  void _schedule() {
    final needed = _active && _watchers.isNotEmpty && !_disposed;
    if (!needed) {
      _poll?.cancel();
      _poll = null;
    } else {
      _poll ??= Timer.periodic(chatInterval, (_) => refreshOpen());
    }
  }

  @override
  void markRead(String id) {
    super.markRead(_resolve(id));
    _markReadOnServer(_resolve(id));
  }

  final Map<String, int> _readUpTo = {};

  void _markReadOnServer(String key) {
    final last = _history[key]?.lastKey();
    final dto = _deals[key];
    if (last == null || dto == null || dto.unreadCount == 0 || !_active || !_watchers.containsKey(key)) return;
    if ((_readUpTo[key] ?? 0) >= last) return;
    _readUpTo[key] = last;
    unawaited(_api.markRead(dto.id, last).catchError((Object e) {
      // Tried again with the next refresh.
      _readUpTo.remove(key);
      debugPrint('Iterra: conversation not marked as read ($e)');
    }));
  }

  // ── writing ──
  @override
  String openThreadFor(Listing listing) {
    final existing = _conversations.buyingThreadFor(listing.id);
    if (existing != null) return existing.id;
    final id = 'n${listing.id}';
    _started[id] = Conversation(
      id: id,
      userId: listing.sellerId,
      listingId: listing.id,
      role: ConversationRole.buying,
      lastMessage: ChatTexts.newConversation,
      time: '',
    );
    return id;
  }

  /// The server's number of conversation [id], opened there when needed.
  Future<int> _number(String id) async {
    final known = numberOf(_resolve(id));
    if (known != null) return known;
    final snapshot = await _api.openConversation(ListingDto.serverId(_started[id]!.listingId)!);
    final key = idOf(snapshot.conversation.id);
    _startedAs[id] = key;
    if (_outbox.remove(id) case final waiting?) _outbox[key] = [...?_outbox[key], ...waiting];
    if (_watchers.remove(id) case final n?) _watchers[key] = (_watchers[key] ?? 0) + n;
    _receive(snapshot);
    return snapshot.conversation.id;
  }

  /// Runs one action on the deal in [id]. True when the backend did it. When
  /// it refused, the deal has usually changed meanwhile: it is read again.
  Future<bool> _act(String id, Future<SnapshotDto> Function(int number) action) async {
    if (isBusy(id)) return false;
    final before = _resolve(id);
    _busy.add(before);
    _notify();
    final generation = _generation;
    try {
      final snapshot = await action(await _number(id));
      if (generation != _generation) return false;
      _receive(snapshot);
      // The answer may start later than what is shown here.
      unawaited(refresh(id));
      unawaited(refreshReservations());
      return true;
    } on ApiException catch (e) {
      if (generation != _generation) return false;
      _failures.add(e);
      if (e.code != null) unawaited(refresh(id));
      return false;
    } finally {
      _busy.remove(before);
      _notify();
    }
  }

  static String _clientId() => 'm_${List.generate(24, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[_random.nextInt(36)]).join()}';

  Future<void> _sending = Future.value();

  Future<bool> _send(String id, _Outgoing out) {
    (_outbox[_resolve(id)] ??= []).add(out);
    _draw(_resolve(id));
    _notify();
    return _deliver(id, out);
  }

  /// One message after the other, so they arrive in the order written.
  Future<bool> _deliver(String id, _Outgoing out) {
    final result = _sending.then((_) => _post(id, out));
    _sending = result.then((_) {});
    return result;
  }

  Future<bool> _post(String id, _Outgoing out) async {
    final generation = _generation;
    try {
      final number = await _number(id);
      if (out.photoPath != null && out.photoUrl == null) {
        out.photoUrl = (await _uploader!.upload(out.photoPath!, photoId: out.clientId)).secureUrl;
      }
      final snapshot = out.text != null
          ? await _api.sendText(number, out.text!, clientId: out.clientId)
          : await _api.sendPhoto(number, out.photoUrl!, clientId: out.clientId);
      if (generation != _generation) return false;
      _receive(snapshot);
      return true;
    } on ApiException catch (e) {
      if (generation != _generation) return false;
      // Kept in the conversation, where a tap sends it again. A refusal is
      // explained; a lost connection is already visible on the message.
      if (e.code != null) _failures.add(e);
    } on PhotoException catch (e) {
      debugPrint('Iterra: photo not sent ($e)');
    }
    out.failed = true;
    _draw(_resolve(id));
    _notify();
    return false;
  }

  @override
  Future<bool> sendText(String id, String text) async {
    final t = text.trim();
    if (t.isEmpty) return false;
    return _send(id, _Outgoing(clientId: _clientId(), time: Formatters.clock(AppClock.now()), text: t));
  }

  @override
  void retryMessage(String id, String clientId) {
    final out = _outbox[_resolve(id)]?.where((o) => o.clientId == clientId && o.failed).firstOrNull;
    if (out == null) return;
    out.failed = false;
    _draw(_resolve(id));
    _notify();
    unawaited(_deliver(id, out));
  }

  @override
  void discardMessage(String id, String clientId) {
    final key = _resolve(id);
    _outbox[key]?.removeWhere((o) => o.clientId == clientId && o.failed);
    _draw(key);
    _notify();
  }

  @override
  Future<bool> editMessage(String id, TextMessage message, String text) async {
    final t = text.trim();
    if (t.isEmpty || t == message.text.of(AppLanguage.en)) return t.isNotEmpty;
    return _change(id, () => _api.editMessage(message.serverId!, t));
  }

  @override
  Future<bool> deleteMessage(String id, int messageId, {required bool forEveryone}) async {
    if (!await _change(id, () => _api.deleteMessage(messageId, forEveryone: forEveryone))) return false;
    if (!forEveryone) {
      final key = _resolve(id);
      _history[key]?.remove(messageId);
      _draw(key);
      _notify();
    }
    return true;
  }

  Future<bool> _change(String id, Future<SnapshotDto> Function() action) async {
    final generation = _generation;
    final snapshot = await _failures.guard(action);
    if (generation != _generation) return false;
    // Refused: the message is usually too old, or gone by now.
    if (snapshot == null) {
      unawaited(refresh(id));
      return false;
    }
    _receive(snapshot);
    return true;
  }

  // ── my inbox ──
  @override
  Future<bool> setPinned(String id, bool pinned) => _organise(id, pinned: pinned);
  @override
  Future<bool> setFlagged(String id, bool flagged) => _organise(id, flagged: flagged);

  Future<bool> _organise(String id, {bool? pinned, bool? flagged}) async {
    final number = numberOf(_resolve(id));
    if (number == null) return false;
    final generation = _generation;
    final dto = await _failures.guard(() => _api.organise(number, pinned: pinned, flagged: flagged));
    if (dto == null || generation != _generation) return false;
    _apply(dto);
    _notify();
    return true;
  }

  @override
  Future<bool> deleteConversation(String id) async {
    final key = _resolve(id);
    final number = numberOf(key);
    if (number == null) return false;
    final generation = _generation;
    final done = await _failures.guard(() async {
      await _api.deleteConversation(number);
      return true;
    });
    if (done == null || generation != _generation) return false;
    _forget(key);
    _notify();
    return true;
  }

  @override
  Future<PhotoIssue?> pickAndSendPhoto(String id) async {
    final picker = _photoPicker;
    if (picker == null || _uploader == null) return PhotoIssue.pickFailed;
    try {
      final paths = await picker.pick(limit: 1);
      if (paths.isNotEmpty) sendPhoto(id, filePath: paths.first);
      return null;
    } on PhotoException catch (e) {
      return e.issue;
    }
  }

  @override
  void sendPhoto(String id, {String? filePath, String? asset}) {
    if (filePath == null) return;
    unawaited(_send(id, _Outgoing(clientId: _clientId(), time: Formatters.clock(AppClock.now()), photoPath: filePath)));
  }

  // ── offers ──
  @override
  Future<String?> submitOffer(Listing listing, int amount, {String? conversationId}) async {
    final id = conversationId ?? openThreadFor(listing);
    final client = _clientId();
    final ok = await _act(id, (number) => _api.makeOffer(number, amount, clientId: client));
    return ok ? _resolve(id) : null;
  }

  @override
  String sendOffer(Listing listing, int amount, {String? conversationId}) => throw UnsupportedError('Use submitOffer');

  @override
  Future<bool> sendCounter(String id, OfferMessage replyingTo, int amount, {String note = ''}) async {
    final client = _clientId();
    final ok = await _act(id, (_) => _api.counterOffer(replyingTo.serverId!, amount, clientId: client));
    if (ok && note.trim().isNotEmpty) unawaited(sendText(id, note));
    return ok;
  }

  @override
  Future<bool> acceptOffer(String id, OfferMessage offer) => _act(id, (_) => _api.answerOffer(offer.serverId!, 'accept'));
  @override
  Future<bool> declineOffer(String id, OfferMessage offer) => _act(id, (_) => _api.answerOffer(offer.serverId!, 'decline'));
  @override
  Future<bool> withdrawOffer(String id, OfferMessage offer) => _act(id, (_) => _api.answerOffer(offer.serverId!, 'withdraw'));

  // ── reservation & meeting ──
  @override
  Future<bool> requestReservation(String id, {int quantity = 1, int? variantId}) =>
      _act(id, (number) => _api.reserve(number, quantity: quantity, variantId: variantId));

  @override
  int quantityIn(String id) => (deal(id)?.activeReservation ?? deal(id)?.pendingReservation)?.quantity ?? 1;

  @override
  VariantChoice? variantIn(String id) => (deal(id)?.activeReservation ?? deal(id)?.pendingReservation)?.variant;

  @override
  Future<bool> answerReservation(String id, {required bool accept}) async {
    final key = _resolve(id);
    // The inbox may not be loaded when the list of requests already is.
    final request = deal(id)?.pendingReservation?.id ??
        _requests.where((r) => r.conversationId == key && r.status == ReservationStatus.pending).firstOrNull?.serverId;
    return request != null && await _act(id, (_) => _api.answerReservation(request, accept: accept));
  }

  @override
  Future<bool> suggestMeetingAt(String id, String place, DateTime at) async {
    final reservation = deal(id)?.activeReservation;
    if (reservation == null) return false;
    return _act(id, (_) => _api.suggestMeeting(reservation.id, place: place, at: at));
  }

  @override
  void suggestMeeting(String id, int placeIndex, {DateTime? at}) => throw UnsupportedError('Use suggestMeetingAt');

  @override
  Future<bool> agreeMeeting(String id, MeetingMessage m) => _act(id, (_) => _api.answerMeeting(m.serverId!, agree: true));
  @override
  Future<bool> declineMeeting(String id, MeetingMessage m) => _act(id, (_) => _api.answerMeeting(m.serverId!, agree: false));

  @override
  Reservation? reservationFor(String listingId) {
    for (final r in _activity.reservations) {
      if (r.listingId == listingId) return r;
    }
    for (final r in [..._pending, ..._past]) {
      if (r.listingId == listingId) return r;
    }
    return null;
  }

  @override
  Future<bool> cancelReservationIn(String id) async {
    final reservation = deal(id)?.activeReservation ?? deal(id)?.pendingReservation;
    return reservation != null && await _act(id, (_) => _api.cancelReservation(reservation.id));
  }

  @override
  Future<bool> cancelReservation(String listingId) async {
    final r = reservationFor(listingId);
    if (r == null || !r.status.isOpen) return false;
    return _act(r.conversationId, (_) => _api.cancelReservation(r.serverId!));
  }

  @override
  void completeHandover(String listingId, {String? conversationId}) => throw UnsupportedError('The backend completes handovers');

  /// Used by the handover: the other person's code, checked by the backend.
  /// Its errors go to the caller, which shows them on the keypad.
  Future<void> confirmHandover(String id, String code) async {
    final reservation = deal(id)?.activeReservation;
    if (reservation == null) throw const ApiException(ApiErrorKind.invalidRequest, 'No active reservation', code: 'reservation_closed');
    _receive(await _api.confirmHandover(reservation.id, code));
    unawaited(refresh(id));
    unawaited(refreshReservations());
  }

  // ── blocking ──
  @override
  List<String> get blockedUserIds => List.unmodifiable(_blockedIds);
  @override
  bool isBlocked(String userId) => _blockedIds.contains(userId);
  @override
  Future<bool> block(String userId) => _setBlocked(userId, true);
  @override
  Future<bool> unblock(String userId) => _setBlocked(userId, false);

  Future<bool> _setBlocked(String userId, bool blocked) async {
    final number = _ids.numberOf(userId);
    if (number == null) return false;
    final done = await _failures.guard(() async {
      await _api.setBlocked(number, blocked);
      return true;
    });
    if (done == null) return false;
    blocked ? _blockedIds.add(userId) : _blockedIds.remove(userId);
    _notify();
    if (blocked) _catalogue.hideSeller(userId);
    onVisibilityChanged?.call();
    // Their conversations are out of reach while either of us blocks the
    // other, and the open deals with them have ended.
    await Future.wait([refreshInbox(), refreshReservations()]);
    return true;
  }

  // ── account ──
  /// Forgets everything of the account that signed out.
  void clear() {
    _generation++;
    _deals.clear();
    _history.clear();
    _cursor.clear();
    _complete.clear();
    _outbox.clear();
    _started.clear();
    _startedAs.clear();
    _blockedIds.clear();
    _revisions.clear();
    _listed.clear();
    _pending = _past = _requests = const [];
    _readUpTo.clear();
    _busy.clear();
    _unread.clear();
    _inboxFailed = false;
    _conversations.conversations.clear();
    _conversations.messages.clear();
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    super.dispose();
  }
}
