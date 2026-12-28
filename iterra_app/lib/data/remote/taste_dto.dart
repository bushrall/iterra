import '../models/recommendation.dart';
import 'json_fields.dart';
import 'listing_dto.dart';

/// One page of "Picked for you".
class PicksPageDto {
  const PicksPageDto({required this.items, required this.next, required this.personal});

  factory PicksPageDto.fromJson(Map<String, dynamic> json) => PicksPageDto(
        items: [
          for (final e in json.read<List<dynamic>>('items').cast<Map<String, dynamic>>())
            (listing: ListingDto.fromJson(e.object('listing')), reason: PickReason.of(e['reason'] as String?)),
        ],
        next: json.read<String?>('next_cursor'),
        personal: json.read<bool>('personal'),
      );

  final List<({ListingDto listing, PickReason? reason})> items;
  final String? next;
  final bool personal;
}

/// The items comparable to another one, closest first.
class SimilarPageDto {
  const SimilarPageDto({required this.items, required this.total, required this.hasSize});

  factory SimilarPageDto.fromJson(Map<String, dynamic> json) => SimilarPageDto(
        items: [
          for (final e in json.read<List<dynamic>>('items').cast<Map<String, dynamic>>())
            (listing: ListingDto.fromJson(e.object('listing')), tier: SimilarTier.of(e['tier'] as String?)),
        ],
        total: json.read<int>('total'),
        hasSize: json.read<bool>('has_size'),
      );

  final List<({ListingDto listing, SimilarTier tier})> items;
  final int total;
  final bool hasSize;
}
