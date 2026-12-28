import 'variant.dart';

/// One line of the transaction ledger: a confirmed handover.
class TransactionRecord {
  const TransactionRecord({
    required this.recordNo,
    required this.listingId,
    required this.sold,
    required this.date,
    required this.amount,
    required this.counterpartId,
    required this.rated,
    this.quantity = 1,
    this.variant,
  });

  final int recordNo;
  final String listingId;

  /// True when I sold the item, false when I bought it.
  final bool sold;
  final String date;
  final int amount;
  final String counterpartId;
  final bool rated;
  final int quantity;
  final VariantChoice? variant;

  TransactionRecord markRated() => TransactionRecord(
        recordNo: recordNo,
        listingId: listingId,
        sold: sold,
        date: date,
        amount: amount,
        counterpartId: counterpartId,
        rated: true,
        quantity: quantity,
        variant: variant,
      );
}
