import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_clock.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/models/variant.dart';
import '../../../../data/models/transaction_record.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../profile/presentation/controllers/transactions_controller.dart';

enum CodeEntryState { typing, invalid, locked, accepted }

/// Verified handover: one person shows a one-time code, the other scans or
/// types it. Codes expire after 10 minutes and allow 3 attempts.
///
/// The controller also knows who the other person is and which record
/// number the handover gets, so the handover screens, the ledger and the
/// review all describe the same exchange (whether I buy or sell).
///
/// This is the demo version: one fixed code, and the other person confirms
/// by themselves. The app runs `LiveHandoverController`.
class HandoverController extends ChangeNotifier {
  HandoverController(this._listings, this._deals, this._transactions);

  final ListingRepository _listings;
  final ConversationsController _deals;
  final TransactionsController _transactions;

  static const demoCode = '482913';
  static const codeLength = 6;
  static const maxAttempts = 3;
  static const codeLifetimeSeconds = 600;
  /// Record number given to the first handover confirmed in the app.
  static const firstRecordNo = 418;

  String _listingId = 'l05';
  String? _counterpartId;
  String? _conversationId;
  bool _iAmSeller = false;
  int _nextRecordNo = firstRecordNo;
  int _recordNo = firstRecordNo;
  DateTime? _completedAt;
  String _entered = '';
  int _attemptsLeft = maxAttempts;
  CodeEntryState _entry = CodeEntryState.typing;
  int _secondsLeft = 582;
  bool _completed = false;
  Timer? _countdown;

  /// False when the phones really exchange a code through the backend: no
  /// simulated scan, no automatic confirmation.
  bool get simulated => true;

  /// My code to show, null until there is one.
  String? get code => demoCode;

  /// Waiting for the backend.
  bool get busy => false;

  /// Asks for a (new) code. False when it was refused.
  Future<bool> issueCode() async {
    regenerateCode();
    return true;
  }

  /// Keypad input. Completes with true when the code was accepted.
  Future<bool> enter(String key) async => press(key);

  /// What is paid at the meeting.
  int get price => _listings.byId(_listingId).price;

  /// Units handed over.
  int get quantity => 1;

  /// The size and color handed over, when there was a choice.
  VariantChoice? get variant => null;

  String get listingId => _listingId;

  /// The other person of the exchange (the seller when I buy, the buyer when I sell).
  String get counterpartId => _counterpartId ?? _listings.byId(_listingId).sellerId;

  /// True when I am the one selling the item.
  bool get iAmSeller => _iAmSeller;

  /// Record number of the current handover (or of the record being rated).
  int get recordNo => _recordNo;

  /// When both people confirmed (null until then).
  DateTime? get completedAt => _completedAt;

  /// Date of the record ("08.12.26"): today for a new handover, the ledger
  /// date when rating an older one.
  String get recordDate => _recordDate ?? Formatters.date(_completedAt ?? AppClock.now());
  String? _recordDate;
  String get entered => _entered;
  int get attemptsLeft => _attemptsLeft;
  CodeEntryState get entryState => _entry;
  int get secondsLeft => _secondsLeft;
  bool get expired => _secondsLeft <= 0;
  bool get completed => _completed;

  /// Prepares a handover for [listingId] (the reserved item). When the
  /// handover starts from a conversation, its other person and my role
  /// (buying or selling) come from that conversation.
  void start(String listingId, {String? conversationId}) {
    final conv = conversationId == null ? null : _deals.conversation(conversationId);
    _listingId = listingId;
    _conversationId = conv?.id;
    _iAmSeller = conv?.role == ConversationRole.selling || _listings.byId(listingId).sellerId == UserRepository.meId;
    _counterpartId = conv?.userId;
    _recordNo = _nextRecordNo;
    _recordDate = null;
    _completedAt = null;
    _entered = '';
    _attemptsLeft = maxAttempts;
    _entry = CodeEntryState.typing;
    _secondsLeft = codeLifetimeSeconds;
    _completed = false;
    notifyListeners();
  }

  /// Points the review screen at an existing ledger record.
  void startReview(TransactionRecord record) {
    _listingId = record.listingId;
    _conversationId = null;
    _iAmSeller = record.sold;
    _counterpartId = record.counterpartId;
    _recordNo = record.recordNo;
    _recordDate = record.date;
    _completed = true;
    notifyListeners();
  }

  // ── show code ──
  void startCountdown() {
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 0) {
        t.cancel();
      } else {
        _secondsLeft--;
      }
      notifyListeners();
    });
  }

  void stopCountdown() => _countdown?.cancel();

  void regenerateCode() {
    _secondsLeft = codeLifetimeSeconds;
    _attemptsLeft = maxAttempts;
    _entry = CodeEntryState.typing;
    _entered = '';
    notifyListeners();
  }

  // ── type code ──
  /// Keypad input. Returns true when the code was accepted.
  bool press(String key) {
    if (_entry == CodeEntryState.locked) return false;
    if (key == 'C') {
      _entered = '';
    } else if (key == '⌫') {
      if (_entered.isNotEmpty) _entered = _entered.substring(0, _entered.length - 1);
    } else if (_entered.length < codeLength) {
      if (_entry == CodeEntryState.invalid) _entered = '';
      _entered += key;
    }
    _entry = CodeEntryState.typing;
    if (_entered.length == codeLength) {
      if (_entered == demoCode) {
        _entry = CodeEntryState.accepted;
      } else {
        _attemptsLeft--;
        _entry = _attemptsLeft <= 0 ? CodeEntryState.locked : CodeEntryState.invalid;
      }
    }
    notifyListeners();
    return _entry == CodeEntryState.accepted;
  }

  /// Puts the keypad in the "invalid code" state with [code] typed (used by the states index).
  void showInvalid(String code) {
    _entered = code;
    _attemptsLeft = maxAttempts - 1;
    _entry = CodeEntryState.invalid;
    notifyListeners();
  }

  // ── confirmation ──
  /// Both people confirmed: the item is sold and the review unlocks.
  void complete() {
    if (_completed) return;
    _completed = true;
    _completedAt = AppClock.now();
    final listing = _listings.byId(_listingId);
    final counterpart = counterpartId;
    _deals.completeHandover(_listingId, conversationId: _conversationId);
    _transactions.add(
      TransactionRecord(
        recordNo: _recordNo,
        listingId: _listingId,
        sold: _iAmSeller,
        date: Formatters.date(_completedAt!),
        amount: listing.price,
        counterpartId: counterpart,
        rated: false,
      ),
    );
    _nextRecordNo = _recordNo + 1;
    notifyListeners();
  }

  @override
  void dispose() {
    _countdown?.cancel();
    super.dispose();
  }
}
