import '../models/stock.dart';
import 'json_fields.dart';
import 'listing_dto.dart';

/// The seller's view of the stock (`GET` and `PUT /listings/{id}/stock`).
class StockDto {
  const StockDto({required this.listing, required this.history});

  factory StockDto.fromJson(Map<String, dynamic> json) => StockDto(
        listing: ListingDto.fromJson(json.object('listing')),
        // A kind from a newer backend is left out.
        history: [...json.list('history', _movement).nonNulls],
      );

  final ListingDto listing;

  /// Newest first.
  final List<StockMovement> history;

  static StockMovement? _movement(Map<String, dynamic> json) {
    final kind = StockChangeKind.values.asNameMap()[json.read<String>('kind')];
    return kind == null
        ? null
        : StockMovement(
            id: json.read<int>('id'),
            kind: kind,
            units: json.read<int>('units'),
            available: json.read<int>('available'),
            variantId: json.read<int?>('variant_id'),
            at: json.date('created_at').toLocal(),
          );
  }
}
