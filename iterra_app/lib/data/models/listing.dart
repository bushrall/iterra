import '../../core/l10n/localized_text.dart';
import 'reference_data.dart';
import 'stock.dart';
import 'variant.dart';

/// [removed]: taken down by its seller; only old conversations still show it.
///
/// [reserved]: every unit left is held. [sold]: sold out, until the seller adds
/// stock.
enum ListingStatus { active, reserved, sold, removed }

/// A label/value line of the listing's specification table.
class ListingAttribute {
  const ListingAttribute(this.label, this.value);
  final LocalizedText label;
  final LocalizedText value;
}

/// Typical resale range for similar items, shown as the "Price check".
class PriceRange {
  const PriceRange(this.low, this.high, this.similarSold);
  final int low;
  final int high;
  final int similarSold;

  bool isFair(int price) => price <= high;
  bool isBelow(int price) => price < low;

  /// Marker position 0..1 on the range bar (clamped to the visible track).
  double position(int price) => ((price - low) / (high - low)).clamp(.04, .96);
}

/// An item for sale.
class Listing {
  const Listing({
    required this.id,
    required this.catalogueNo,
    required this.categoryId,
    required this.title,
    required this.subtitle,
    required this.price,
    required this.condition,
    required this.wilayaId,
    required this.distanceKm,
    required this.sellerId,
    required this.status,
    required this.description,
    required this.priceRange,
    required this.postedDaysAgo,
    this.wasPrice,
    this.reason,
    this.attributes = const [],
    this.photoCount = 3,
    this.openToOffers = true,
    this.publishedAt,
    this.imageUrls = const [],
    this.savedCount = 0,
    this.stock,
    this.variants = const [],
  });

  /// Stands in for an item that is not loaded, or no longer exists.
  factory Listing.unknown(String id) => Listing(
        id: id,
        catalogueNo: 0,
        categoryId: 'other',
        title: const LocalizedText.all('—'),
        subtitle: const LocalizedText.all(''),
        price: 0,
        condition: ItemCondition.good,
        wilayaId: 'alger',
        distanceKm: 0,
        sellerId: '',
        status: ListingStatus.removed,
        description: const LocalizedText.all(''),
        priceRange: const PriceRange(0, 0, 0),
        postedDaysAgo: 0,
        photoCount: 0,
        openToOffers: false,
      );

  final String id;
  final int catalogueNo;
  final String categoryId;
  final LocalizedText title;
  final LocalizedText subtitle;
  final int price;
  final int? wasPrice;
  final ItemCondition condition;
  final String wilayaId;
  final int distanceKm;
  final String sellerId;
  final ListingStatus status;
  final RecommendationReason? reason;
  final List<ListingAttribute> attributes;
  final LocalizedText description;
  final PriceRange priceRange;
  final int postedDaysAgo;
  final int photoCount;

  /// Whether buyers may send offers. Set by the seller when publishing.
  final bool openToOffers;

  /// When the backend stored the listing (UTC). Null for the mock catalogue,
  /// which only knows [postedDaysAgo].
  final DateTime? publishedAt;

  /// Real photos (secure Cloudinary URLs), cover first. Empty for the mock
  /// catalogue, which shows category artwork instead.
  final List<String> imageUrls;

  /// How many people saved this item (from the backend).
  final int savedCount;

  /// The units of the item. Null in the demo and with a backend that does not
  /// count them: then it is a single item.
  final ListingStock? stock;

  /// Sizes and colors to choose from. Empty: there is one kind only.
  final List<ListingVariant> variants;

  bool get hasVariants => variants.isNotEmpty;

  /// Several identical units: quantities are shown and asked for.
  bool get isMultiple => stock?.isMultiple ?? false;

  /// What a buyer can ask for now.
  int get available => stock?.available ?? (isActive ? 1 : 0);

  bool get isActive => status == ListingStatus.active;
  bool get isSold => status == ListingStatus.sold;
  bool get isReserved => status == ListingStatus.reserved;

  /// Price drop in percent when the item was cheaper than before.
  int? get dropPercent => wasPrice == null ? null : ((1 - price / wasPrice!) * 100).round();

  Listing copyWith({ListingStatus? status, int? price, String? sellerId, int? savedCount}) => Listing(
        id: id,
        catalogueNo: catalogueNo,
        categoryId: categoryId,
        title: title,
        subtitle: subtitle,
        price: price ?? this.price,
        wasPrice: wasPrice,
        condition: condition,
        wilayaId: wilayaId,
        distanceKm: distanceKm,
        sellerId: sellerId ?? this.sellerId,
        status: status ?? this.status,
        reason: reason,
        attributes: attributes,
        description: description,
        priceRange: priceRange,
        postedDaysAgo: postedDaysAgo,
        photoCount: photoCount,
        openToOffers: openToOffers,
        publishedAt: publishedAt,
        imageUrls: imageUrls,
        savedCount: savedCount ?? this.savedCount,
        stock: stock,
        variants: variants,
      );
}
