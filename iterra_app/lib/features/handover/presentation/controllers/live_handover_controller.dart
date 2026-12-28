import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_clock.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/models/variant.dart';
import '../../../../data/models/transaction_record.dart';
import '../../../../data/remote/action_failures.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../data/remote/iterra_api.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../messages/presentation/controllers/live_conversations_controller.dart';
import 'handover_controller.dart';

/// The handover through the backend. One person asks for a one-time code
/// and shows it; the other types it. The backend checks the code, counts the
/// attempts and records the sale, and both phones then read the same result
/// from their conversation.
///
/// It implements the demo's interface instead of extending it, so none of
/// the demo's shortcuts can be reached from here.
class LiveHandoverController extends ChangeNotifier implements HandoverController {
  LiveHandoverController(this._api, this._listings, this._deals, this._failures) {
    _deals.addListener(_follow);
  }

  final IterraApi _api;
  final ListingRepository _listings;
  final LiveConversationsController _deals;
  final ActionFailures _failures;

  String _listingId = '';
  String? _conversationId;
  String? _counterpartId;
  bool _iAmSeller = false;
  int _recordNo = 0;
  int? _price;
  int _quantity = 1;
  VariantChoice? _variant;
  DateTime? _completedAt;
  String? _recordDate;
  bool _completed = false;

  String? _code;
  DateTime? _codeExpiresAt;
  Timer? _countdown;
  bool _watching = false;

  String _entered = '';
  int _attemptsLeft = HandoverController.maxAttempts;
  CodeEntryState _entry = CodeEntryState.typing;
  bool _busy = false;
  bool _disposed = false;

  @override
  bool get simulated => false;
  @override
  String? get code => _code;
  @override
  bool get busy => _busy;
  @override
  int get price => _price ?? _listings.byId(_listingId).price;
  @override
  int get quantity => _quantity;
  @override
  VariantChoice? get variant => _variant;
  @override
  String get listingId => _listingId;
  @override
  String get counterpartId => _counterpartId ?? _listings.byId(_listingId).sellerId;
  @override
  bool get iAmSeller => _iAmSeller;

  /// Number of the completed handover, 0 until there is one.
  @override
  int get recordNo => _recordNo;
  @override
  DateTime? get completedAt => _completedAt;
  @override
  String get recordDate => _recordDate ?? Formatters.date(_completedAt ?? AppClock.now());
  @override
  String get entered => _entered;
  @override
  int get attemptsLeft => _attemptsLeft;
  @override
  CodeEntryState get entryState => _entry;
  @override
  int get secondsLeft {
    final end = _codeExpiresAt;
    return end == null ? 0 : end.difference(AppClock.now()).inSeconds.clamp(0, HandoverController.codeLifetimeSeconds);
  }

  @override
  bool get expired => _codeExpiresAt != null && secondsLeft <= 0;
  @override
  bool get completed => _completed;

  @override
  void start(String listingId, {String? conversationId}) {
    final id = conversationId ?? _deals.reservationFor(listingId)?.conversationId;
    final conversation = id == null ? null : _deals.conversation(id);
    _reset();
    _listingId = listingId;
    _conversationId = conversation?.id;
    _iAmSeller = conversation?.role == ConversationRole.selling;
    _counterpartId = conversation?.userId;
    _price = id == null ? null : _deals.agreedPrice(id);
    _quantity = id == null ? 1 : _deals.quantityIn(id);
    _variant = id == null ? null : _deals.variantIn(id);
    _follow();
    _notify();
  }

  @override
  void startReview(TransactionRecord record) {
    _reset();
    _listingId = record.listingId;
    _iAmSeller = record.sold;
    _counterpartId = record.counterpartId;
    _recordNo = record.recordNo;
    _recordDate = record.date;
    _price = record.amount;
    _quantity = record.quantity;
    _variant = record.variant;
    _completed = true;
    _notify();
  }

  void _reset() {
    stopCountdown();
    _conversationId = null;
    _counterpartId = null;
    _iAmSeller = false;
    _recordNo = 0;
    _recordDate = null;
    _price = null;
    _quantity = 1;
    _variant = null;
    _completedAt = null;
    _completed = false;
    _code = null;
    _codeExpiresAt = null;
    _entered = '';
    _attemptsLeft = HandoverController.maxAttempts;
    _entry = CodeEntryState.typing;
    _busy = false;
  }

  /// The conversation tells both phones when the sale is recorded.
  void _follow() {
    final id = _conversationId;
    if (id == null || _completed) return;
    final record = _deals.deal(id)?.completedHandoverId;
    if (record == null) return;
    _recordNo = record;
    _completed = true;
    _completedAt = AppClock.now();
    _code = null;
    _codeExpiresAt = null;
    _notify();
  }

  // ── show code ──
  @override
  Future<bool> issueCode() async {
    final id = _conversationId;
    final reservation = id == null ? null : _deals.deal(id)?.activeReservation;
    if (reservation == null || _busy) return false;
    _busy = true;
    _code = null;
    _codeExpiresAt = null;
    _notify();
    final issued = await _failures.guard(() => _api.issueHandoverCode(reservation.id));
    if (issued != null) {
      _code = issued.code;
      _codeExpiresAt = issued.expiresAt.toLocal();
    }
    _busy = false;
    _notify();
    return issued != null;
  }

  /// Counts down on the code screen, and watches for the other person.
  @override
  void startCountdown() {
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) => _notify());
    final id = _conversationId;
    if (id != null && !_watching) {
      _watching = true;
      _deals.watch(id);
    }
  }

  @override
  void stopCountdown() {
    _countdown?.cancel();
    _countdown = null;
    if (_watching) _deals.unwatch(_conversationId!);
    _watching = false;
  }

  @override
  void regenerateCode() {
    _entered = '';
    _entry = CodeEntryState.typing;
    _attemptsLeft = HandoverController.maxAttempts;
    _code = null;
    _codeExpiresAt = null;
    _notify();
  }

  // ── type code ──
  @override
  Future<bool> enter(String key) async {
    if (_busy || _entry == CodeEntryState.locked || _entry == CodeEntryState.accepted) return false;
    if (_entry == CodeEntryState.invalid) _entered = '';
    if (key == 'C') {
      _entered = '';
    } else if (key == '⌫') {
      if (_entered.isNotEmpty) _entered = _entered.substring(0, _entered.length - 1);
    } else if (_entered.length < HandoverController.codeLength) {
      _entered += key;
    }
    _entry = CodeEntryState.typing;
    _notify();
    final id = _conversationId;
    if (_entered.length < HandoverController.codeLength || id == null) return false;

    _busy = true;
    _notify();
    try {
      await _deals.confirmHandover(id, _entered);
      _entry = CodeEntryState.accepted;
      _follow();
      return true;
    } on ApiException catch (e) {
      final left = e.extra['attempts_left'];
      if (left is int) _attemptsLeft = left;
      switch (e.code) {
        case 'wrong_code':
          _entry = CodeEntryState.invalid;
        case 'code_locked':
          _entry = CodeEntryState.locked;
        case 'handover_completed':
          // Confirmed by an earlier attempt whose answer was lost.
          await _deals.refresh(id);
          _follow();
          return _completed;
        default:
          _entered = '';
          _failures.add(e);
      }
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  @override
  bool press(String key) => throw UnsupportedError('Use enter');
  @override
  void showInvalid(String code) => throw UnsupportedError('Demo only');
  @override
  void complete() => throw UnsupportedError('The backend completes handovers');

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _countdown?.cancel();
    _deals.removeListener(_follow);
    super.dispose();
  }
}
