import 'package:material_ui/material_ui.dart';

import '../../../../data/models/transaction_record.dart';
import '../../../../data/repositories/activity_repository.dart';

/// The transaction ledger: one line per confirmed handover.
class TransactionsController extends ChangeNotifier {
  TransactionsController(this._activity);

  final ActivityRepository _activity;

  /// Older records exist on the server in the real app; the sample shows the latest ones.
  static const olderRecords = 6;

  /// Records that exist but are not listed.
  int get notListed => olderRecords;

  List<TransactionRecord> get all => List.unmodifiable(_activity.transactions);
  int get count => _activity.transactions.length + olderRecords;

  /// The most recent record about [listingId], if any: with this person, when
  /// several people bought units of it.
  TransactionRecord? latestFor(String listingId, {String? withPerson}) {
    for (final t in _activity.transactions) {
      if (t.listingId == listingId && (withPerson == null || t.counterpartId == withPerson)) return t;
    }
    return null;
  }

  void add(TransactionRecord r) {
    _activity.transactions.insert(0, r);
    notifyListeners();
  }

  /// Marks the record as rated (or the latest unrated one when [recordNo] is unknown).
  void markRated(int recordNo) {
    var i = _activity.transactions.indexWhere((t) => t.recordNo == recordNo);
    if (i < 0) i = _activity.transactions.indexWhere((t) => !t.rated);
    if (i < 0) return;
    _activity.transactions[i] = _activity.transactions[i].markRated();
    notifyListeners();
  }
}
