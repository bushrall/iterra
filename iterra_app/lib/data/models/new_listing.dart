import 'listing.dart';
import 'reference_data.dart';
import 'variant.dart';

/// What the seller submits when publishing. The backend adds the id, the
/// status and the publication date.
class NewListing {
  const NewListing({
    required this.title,
    required this.description,
    required this.price,
    required this.categoryId,
    required this.condition,
    required this.wilayaId,
    required this.sellerId,
    required this.openToOffers,
    required this.photoCount,
    this.attributes = const [],
    this.imageRefs = const [],
    this.publishKey,
    this.quantity = 1,
    this.variants = const [],
  });

  final String title;
  final String description;

  /// Whole DZD.
  final int price;
  final String categoryId;
  final ItemCondition condition;
  final String wilayaId;

  /// Demo profile id until real accounts exist (see the backend README).
  final String sellerId;
  final bool openToOffers;

  /// Number of photos. With real photos it equals [imageRefs].length.
  final int photoCount;
  final List<ListingAttribute> attributes;

  /// Secure Cloudinary URLs returned by `POST /uploads/images`, in order
  /// (cover first). Empty when photos are simulated.
  final List<String> imageRefs;

  /// Sent as the `Idempotency-Key` header: the same key never creates a
  /// second listing.
  final String? publishKey;

  /// Identical units for sale. Not used with [variants].
  final int quantity;

  /// Sizes and colors, each with its units.
  final List<({VariantChoice choice, int quantity})> variants;
}
