import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/localized_text.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/mock/mock_activity.dart';
import '../../../../data/mock/mock_conversations.dart';
import '../../../../data/mock/mock_photos.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/models/variant.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/reservation.dart';
import '../../../../data/photos/photo_issue.dart';
import '../../../../data/photos/photo_picker.dart';
import '../../../../data/repositories/activity_repository.dart';
import '../../../../data/repositories/conversation_repository.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../domain/chat_texts.dart';
import '../../domain/meeting_slots.dart';

enum InboxTab { buying, selling, offers, flagged }

/// Messages and deals: conversations, structured offers, reservations,
/// meetings and blocking. The other person is simulated with short timers
/// so the negotiation flow can be demonstrated end-to-end without a backend.
///
/// The app itself runs `LiveConversationsController`, which keeps the same
/// reading side and does every action on the backend. Actions complete with
/// true when they worked; the live version reports why they did not.
class ConversationsController extends ChangeNotifier {
  ConversationsController(this._repo, this._listings, this._activity, {this.replyDelay = const Duration(milliseconds: 1800), PhotoPicker? photoPicker, Iterable<String> blocked = mockBlockedUserIds})
      : _picker = photoPicker,
        _blocked = {...blocked} {
    // Continue numbering after the offers already in the sample history.
    for (final ms in _repo.messages.values) {
      for (final m in ms.whereType<OfferMessage>()) {
        if (m.number >= _offerNo) _offerNo = m.number + 1;
      }
    }
  }

  final ConversationRepository _repo;

  /// The phone's gallery for photos sent in a chat. Null in tests and
  /// screenshots: a bundled photo of the item is sent instead.
  final PhotoPicker? _picker;
  final ListingRepository _listings;
  final ActivityRepository _activity;
  final Set<String> _blocked;
  final List<Timer> _timers = [];

  /// How long the simulated other person takes to answer.
  final Duration replyDelay;

  int _offerNo = 1;

  /// Number the next offer will get (shown on the offer sheet before sending).
  int get nextOfferNo => _offerNo;

  // ── live only: the demo has everything in memory ──
  /// True while the first load of conversation [id] is running.
  bool isLoading(String id) => false;

  /// True once conversation [id] could not be read and shows nothing of it.
  bool loadFailed(String id) => false;

  /// Reads conversation [id] again after a failure.
  Future<void> watchAgain(String id) async {}

  /// True while an action on the deal in [id] is waiting for its answer.
  bool isBusy(String id) => false;

  /// True once the inbox could not be loaded and shows nothing.
  bool get inboxFailed => false;
  bool get inboxLoading => false;

  /// Follows conversation [id] while a screen shows it.
  void watch(String id) {}
  void unwatch(String id) {}
  Future<void> refreshInbox() async {}

  /// Older messages that are not loaded yet.
  bool hasOlder(String id) => false;
  Future<void> loadOlder(String id) async {}

  /// Sends a message that did not leave the phone again.
  void retryMessage(String id, String clientId) {}

  /// Whether a meeting can be suggested now, and in free words.
  bool canSuggestMeeting(String id) => true;
  bool get freeMeetingPlaces => false;

  /// The agreed price of the deal in [id], or null.
  int? agreedPrice(String id) => null;

  /// True when an action needs the backend's agreement about who I am: the
  /// buyer or the seller may cancel, not only the buyer.
  bool canCancelReservation(String id) => false;
  Future<bool> cancelReservationIn(String id) async => false;
  Future<bool> declineMeeting(String id, MeetingMessage m) async => false;
  Future<bool> suggestMeetingAt(String id, String place, DateTime at) async => false;

  /// The buyer asked for the item and the seller has not answered yet. In
  /// the demo the simulated seller agrees after a moment.
  bool isRequested(String id) => false;

  /// The seller's answer to the request in conversation [id].
  Future<bool> answerReservation(String id, {required bool accept}) async => false;

  /// Requests from buyers, to answer first, then confirmed, then past.
  List<Reservation> get reservationRequests => const [];
  int get requestsToAnswer => reservationRequests.where((r) => r.status == ReservationStatus.pending).length;

  /// My own requests the sellers have not answered, and what is over.
  List<Reservation> get pendingReservations => const [];
  List<Reservation> get pastReservations => const [];
  Future<void> refreshReservations() async {}

  /// Changes a text of mine, for both people.
  Future<bool> editMessage(String id, TextMessage message, String text) async => false;

  /// Deletes a message from my phone only, or (mine only) for both people.
  Future<bool> deleteMessage(String id, int messageId, {required bool forEveryone}) async => false;

  /// Gives up on a message that could not be sent.
  void discardMessage(String id, String clientId) {}

  /// Sends an offer from the offer sheet: the conversation id, or null when
  /// the offer was refused.
  Future<String?> submitOffer(Listing listing, int amount, {String? conversationId}) async =>
      sendOffer(listing, amount, conversationId: conversationId);

  // ── my inbox ──
  Future<bool> setPinned(String id, bool pinned) async {
    _repo.byId(id)?.pinned = pinned;
    notifyListeners();
    return true;
  }

  Future<bool> setFlagged(String id, bool flagged) async {
    _repo.byId(id)?.flagged = flagged;
    notifyListeners();
    return true;
  }

  /// Removes the conversation from my inbox; the other person keeps theirs.
  Future<bool> deleteConversation(String id) async {
    _repo.conversations.removeWhere((c) => c.id == id);
    _repo.messages.remove(id);
    notifyListeners();
    return true;
  }

  // ── conversations ──
  /// Pinned conversations first, the others in the order of the repository.
  List<Conversation> inbox(InboxTab tab) {
    final all = _ofTab(tab);
    return [...all.where((c) => c.pinned), ...all.where((c) => !c.pinned)];
  }

  List<Conversation> _ofTab(InboxTab tab) => _repo.conversations.where((c) {
        return switch (tab) {
          InboxTab.buying => c.role == ConversationRole.buying,
          InboxTab.selling => c.role == ConversationRole.selling,
          InboxTab.offers => c.state == DealState.offer || c.state == DealState.countered,
          InboxTab.flagged => c.flagged,
        };
      }).toList();

  int countFor(InboxTab tab) => _ofTab(tab).length;
  int get unreadTotal => _repo.conversations.fold(0, (a, c) => a + c.unread);

  Conversation conversation(String id) => _repo.byId(id) ?? _repo.conversations.first;
  bool exists(String id) => _repo.byId(id) != null;
  List<ChatMessage> messages(String id) => _repo.messagesOf(id);

  /// True while the conversation holds a reservation that was not cancelled.
  bool hasReservation(String id) => messages(id).any((m) => m is ReservationMessage && !m.cancelled);
  bool meetingAgreed(String id) => messages(id).any((m) => m is MeetingMessage && m.status == MeetingStatus.agreed);

  /// True once the item of the conversation has been handed over (sold).
  bool isClosed(String id) => _listings.maybeById(conversation(id).listingId)?.isSold ?? false;

  /// My handover in this conversation is done. With several units the item
  /// may still be for sale.
  bool isCompleted(String id) => isClosed(id);

  /// Units of the open reservation or request.
  int quantityIn(String id) => 1;

  /// The size and color a buyer looked at, by listing: proposed when they
  /// reserve it.
  final Map<String, int> chosenVariants = {};

  /// Its size and color, when there was a choice.
  VariantChoice? variantIn(String id) => null;

  /// 0 listed · 1 reserved · 2 handover · 3 done — feeds the status path.
  int stageOf(String id) => isClosed(id) ? 3 : meetingAgreed(id) ? 2 : hasReservation(id) ? 1 : 0;

  /// Index of the meeting place agreed in [id] (the latest one), or null.
  int? agreedPlaceIndex(String id) => agreedMeeting(id)?.placeIndex;

  /// The latest agreed meeting in [id], if any (place and time).
  MeetingMessage? agreedMeeting(String id) {
    if (!exists(id)) return null;
    final agreed = messages(id).whereType<MeetingMessage>().where((m) => m.status == MeetingStatus.agreed);
    return agreed.isEmpty ? null : agreed.last;
  }

  /// When the current hold on [listingId] ends, from any of my threads about
  /// it (buying or selling). Null when no live reservation is known.
  DateTime? holdEndFor(String listingId) {
    for (final r in _activity.reservations) {
      if (r.listingId == listingId && !r.expired) return r.heldUntil;
    }
    for (final c in _repo.conversations.where((c) => c.listingId == listingId)) {
      final holds = messages(c.id).whereType<ReservationMessage>().where((m) => !m.cancelled);
      if (holds.isNotEmpty) return holds.last.until;
    }
    return null;
  }

  void markRead(String id) {
    final c = _repo.byId(id);
    if (c == null || c.unread == 0) return;
    c.unread = 0;
    notifyListeners();
  }

  /// Opens (or creates) my buying thread for a listing.
  String openThreadFor(Listing listing) {
    final existing = _repo.buyingThreadFor(listing.id);
    if (existing != null) return existing.id;
    final c = Conversation(
      id: 'n${listing.id}',
      userId: listing.sellerId,
      listingId: listing.id,
      role: ConversationRole.buying,
      lastMessage: ChatTexts.newConversation,
      time: _now(),
    );
    _repo.insertConversation(c);
    _repo.messagesOf(c.id).add(const SystemNote(ChatTexts.safetyNote));
    notifyListeners();
    return c.id;
  }

  Future<bool> sendText(String id, String text) async {
    final t = text.trim();
    if (t.isEmpty) return false;
    _push(id, TextMessage(incoming: false, text: LocalizedText.all(t), time: _now()));
    _touch(id, LocalizedText.all(t));
    if (messages(id).whereType<TextMessage>().where((m) => !m.incoming).length == 1 &&
        !messages(id).any((m) => m is TextMessage && m.incoming)) {
      _later(() => _push(id, TextMessage(incoming: true, text: ChatTexts.replyAvailable, time: _now())));
    }
    return true;
  }

  /// Opens the gallery and sends the chosen photo in [id]. Returns the
  /// problem when the gallery could not be used, null otherwise (also when
  /// the person cancelled).
  Future<PhotoIssue?> pickAndSendPhoto(String id) async {
    final picker = _picker;
    if (picker == null) {
      final c = _repo.byId(id);
      final photos = c == null ? const <String>[] : MockPhotos.forId(c.listingId);
      sendPhoto(id, asset: photos.isEmpty ? 'assets/images/backgrounds/login-light.jpg' : photos.last);
      return null;
    }
    try {
      final paths = await picker.pick(limit: 1);
      if (paths.isNotEmpty) sendPhoto(id, filePath: paths.first);
      return null;
    } on PhotoException catch (e) {
      return e.issue;
    }
  }

  void sendPhoto(String id, {String? filePath, String? asset}) {
    if (_repo.byId(id) == null) return;
    _push(id, PhotoMessage(incoming: false, time: _now(), filePath: filePath, asset: asset));
    _touch(id, ChatTexts.photoSent);
  }

  // ── offers ──
  /// Sends an offer on [listing]; returns the conversation id.
  String sendOffer(Listing listing, int amount, {String? conversationId}) {
    final id = conversationId ?? openThreadFor(listing);
    for (final m in messages(id).whereType<OfferMessage>()) {
      if (m.status == OfferStatus.pending) m.status = OfferStatus.countered;
    }
    final offer = OfferMessage(incoming: false, amount: amount, number: _offerNo++, status: OfferStatus.pending, time: _now());
    _push(id, offer);
    _setState(id, DealState.offer, ChatTexts.yourOffer.withSuffix(' · ${Formatters.amount(amount)}'));
    // The seller accepts after a short moment (demo).
    _later(() {
      if (offer.status != OfferStatus.pending) return;
      offer.status = OfferStatus.accepted;
      _accept(id, amount);
    }, factor: 1.2);
    return id;
  }

  Future<bool> acceptOffer(String id, OfferMessage offer) async {
    offer.status = OfferStatus.accepted;
    _accept(id, offer.amount);
    _later(() => _push(id, TextMessage(incoming: true, text: ChatTexts.replyWhenMeet, time: _now())), factor: .8);
    return true;
  }

  Future<bool> declineOffer(String id, OfferMessage offer) async {
    offer.status = OfferStatus.declined;
    _push(id, const SystemNote(ChatTexts.youDeclined));
    _setState(id, DealState.active, ChatTexts.youDeclined);
    return true;
  }

  Future<bool> withdrawOffer(String id, OfferMessage offer) async {
    offer.status = OfferStatus.declined;
    _push(id, const SystemNote(ChatTexts.youWithdrew));
    _setState(id, DealState.active, ChatTexts.youWithdrew);
    return true;
  }

  Future<bool> sendCounter(String id, OfferMessage replyingTo, int amount, {String note = ''}) async {
    replyingTo.status = OfferStatus.countered;
    final offer = OfferMessage(incoming: false, amount: amount, number: _offerNo++, status: OfferStatus.pending, time: _now(), isCounter: true);
    _push(id, offer);
    if (note.trim().isNotEmpty) _push(id, TextMessage(incoming: false, text: LocalizedText.all(note.trim()), time: _now()));
    _setState(id, DealState.countered, ChatTexts.counteroffer.withSuffix(' · ${Formatters.amount(amount)}'));
    _later(() {
      if (offer.status != OfferStatus.pending) return;
      offer.status = OfferStatus.accepted;
      _accept(id, amount);
      _push(id, TextMessage(incoming: true, text: ChatTexts.replyDeal, time: _now()));
    }, factor: 1.1);
    return true;
  }

  void _accept(String id, int amount) {
    _push(id, SystemNote(ChatTexts.offerAccepted, amount: amount));
    if (!hasReservation(id)) _reserve(id, 24);
  }

  // ── reservation & meeting ──
  Future<bool> requestReservation(String id, {int quantity = 1, int? variantId}) async {
    _push(id, const SystemNote(ChatTexts.reservationRequested));
    _later(() => _reserve(id, 24), factor: .8);
    return true;
  }

  void _reserve(String id, int hours) {
    final until = AppClock.now().add(Duration(hours: hours));
    _push(id, ReservationMessage(until: until));
    final c = conversation(id);
    _setState(id, DealState.reserved, ChatTexts.reserved);
    if (c.role == ConversationRole.buying && !_activity.reservations.any((r) => r.listingId == c.listingId)) {
      _activity.reservations.insert(
        0,
        Reservation(listingId: c.listingId, conversationId: id, heldUntil: until, code: 'R-0${400 + _activity.reservations.length * 7}'),
      );
    }
    _listings.setStatus(c.listingId, ListingStatus.reserved);
  }

  /// Suggest [placeIndex] at [at] (defaults to the sheet's default slot).
  void suggestMeeting(String id, int placeIndex, {DateTime? at}) {
    final m = MeetingMessage(placeIndex: placeIndex, at: at ?? MeetingSlots.resolve(MeetingSlots.defaultIndex), status: MeetingStatus.pending);
    _push(id, m);
    _touch(id, ChatTexts.meetingSuggested);
    _later(() => agreeMeeting(id, m));
  }

  Future<bool> agreeMeeting(String id, MeetingMessage m) async {
    if (m.status == MeetingStatus.agreed) return true;
    for (final other in messages(id).whereType<MeetingMessage>()) {
      other.status = MeetingStatus.agreed;
    }
    _push(id, const SystemNote(ChatTexts.meetingAgreed));
    _touch(id, ChatTexts.meetingAgreed);
    final c = conversation(id);
    final i = _activity.reservations.indexWhere((r) => r.listingId == c.listingId);
    if (i >= 0) {
      final r = _activity.reservations[i];
      _activity.reservations[i] = r.copyWith(meetingAgreed: true);
    }
    notifyListeners();
    return true;
  }

  // ── reservations (buyer side) ──
  List<Reservation> get reservations => List.unmodifiable(_activity.reservations);

  Reservation? reservationFor(String listingId) {
    for (final r in _activity.reservations) {
      if (r.listingId == listingId) return r;
    }
    return listingId == mockExpiredReservation.listingId ? mockExpiredReservation : null;
  }

  int get reservedTotal => _activity.reservations.fold(0, (a, r) => a + (r.price ?? _listings.byId(r.listingId).price));

  Future<bool> cancelReservation(String listingId) async {
    final r = reservationFor(listingId);
    _activity.reservations.removeWhere((x) => x.listingId == listingId);
    _listings.setStatus(listingId, ListingStatus.active);
    if (r != null && _repo.byId(r.conversationId) != null) {
      for (final m in messages(r.conversationId)) {
        if (m is ReservationMessage) m.status = ReservationStatus.cancelled;
        if (m is MeetingMessage && m.status != MeetingStatus.cancelled) m.status = MeetingStatus.cancelled;
      }
      _push(r.conversationId, const SystemNote(ChatTexts.reservationCancelled));
      _setState(r.conversationId, DealState.active, ChatTexts.reservationCancelled);
    }
    notifyListeners();
    return true;
  }

  /// Called when both people confirmed the handover. The note goes into
  /// [conversationId] when known, otherwise into my buying thread.
  void completeHandover(String listingId, {String? conversationId}) {
    _activity.reservations.removeWhere((x) => x.listingId == listingId);
    _listings.setStatus(listingId, ListingStatus.sold);
    final c = (conversationId == null ? null : _repo.byId(conversationId)) ?? _repo.buyingThreadFor(listingId);
    if (c != null) {
      _push(c.id, const SystemNote(ChatTexts.handoverConfirmed));
      _setState(c.id, DealState.completed, ChatTexts.handoverConfirmed);
    }
    notifyListeners();
  }

  // ── blocking ──
  List<String> get blockedUserIds => List.unmodifiable(_blocked);
  bool isBlocked(String userId) => _blocked.contains(userId);

  Future<bool> block(String userId) async {
    if (!_blocked.add(userId)) return true;
    for (final c in _repo.conversations.where((c) => c.userId == userId)) {
      c.state = DealState.blocked;
      c.lastMessage = ChatTexts.blocked;
      final ms = messages(c.id);
      if (ms.whereType<BlockedNotice>().isEmpty) ms.add(const BlockedNotice());
    }
    notifyListeners();
    return true;
  }

  Future<bool> unblock(String userId) async {
    _blocked.remove(userId);
    for (final c in _repo.conversations.where((c) => c.userId == userId)) {
      c.state = DealState.active;
      messages(c.id).removeWhere((m) => m is BlockedNotice);
    }
    notifyListeners();
    return true;
  }

  // ── helpers ──
  void _push(String id, ChatMessage m) {
    messages(id).add(m);
    notifyListeners();
  }

  void _touch(String id, LocalizedText last) {
    final c = _repo.byId(id);
    if (c == null) return;
    c
      ..lastMessage = last
      ..time = _now();
    notifyListeners();
  }

  void _setState(String id, DealState s, LocalizedText last) {
    final c = _repo.byId(id);
    if (c == null) return;
    c.state = s;
    _touch(id, last);
  }

  void _later(VoidCallback fn, {double factor = 1}) {
    late final Timer t;
    t = Timer(replyDelay * factor, () {
      _timers.remove(t);
      fn();
      notifyListeners();
    });
    _timers.add(t);
  }

  static String _now() => Formatters.clock(AppClock.now());

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }
}
