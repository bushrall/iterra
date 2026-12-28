/// What buyers are told about the units left. Decided by the backend, which
/// holds the thresholds.
enum StockLevel {
  available,
  fewLeft,
  lastItem,

  /// Nothing left for now, but every unit is only held.
  reserved,
  soldOut,
  removed,
}

/// The units of a listing. [total] = [available] + [reserved] + [sold].
class ListingStock {
  const ListingStock({
    required this.initial,
    required this.total,
    required this.available,
    required this.reserved,
    required this.sold,
    required this.level,
  });

  /// Units offered when the item was published.
  final int initial;

  /// Units offered in all so far.
  final int total;

  /// What a buyer can still ask for.
  final int available;

  /// Held by confirmed reservations.
  final int reserved;

  /// Handed over.
  final int sold;
  final StockLevel level;

  /// More than one unit was offered: quantities are worth showing.
  bool get isMultiple => total > 1 || initial > 1;
}

enum StockChangeKind { published, adjusted, reserved, released, sold }

/// One line of the stock history.
class StockMovement {
  const StockMovement({required this.id, required this.kind, required this.units, required this.available, required this.at, this.variantId});
  final int id;
  final StockChangeKind kind;

  /// Which size or color; null for a listing without any.
  final int? variantId;

  /// Negative only when the seller took units away.
  final int units;

  /// Left for new buyers after the change.
  final int available;
  final DateTime at;
}
