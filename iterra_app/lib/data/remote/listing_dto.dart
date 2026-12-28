import 'dart:math' as math;

import '../../core/l10n/localized_text.dart';
import '../../features/sell/domain/sell_form_config.dart';
import '../models/listing.dart';
import '../models/new_listing.dart';
import '../models/reference_data.dart';
import '../models/stock.dart';
import '../models/variant.dart';
import '../reference/category_catalog.dart';
import 'account_dto.dart';

/// JSON shape of a listing returned by the backend (`GET/POST /listings`).
/// Parsing is strict: anything unexpected throws a [FormatException].
class ListingDto {
  const ListingDto({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.categoryId,
    required this.condition,
    required this.wilayaId,
    required this.sellerId,
    required this.openToOffers,
    required this.status,
    required this.photoCount,
    required this.imageRefs,
    required this.attributes,
    required this.createdAt,
    this.seller,
    this.favouriteCount = 0,
    this.stock,
    this.variants = const [],
  });

  factory ListingDto.fromJson(Map<String, dynamic> json) {
    T field<T>(String key) {
      final v = json[key];
      if (v is! T) throw FormatException('Field "$key" is missing or has the wrong type', json);
      return v;
    }

    final createdAt = DateTime.tryParse(field<String>('created_at'));
    if (createdAt == null) throw FormatException('Bad created_at', json['created_at']);
    return ListingDto(
      id: field<int>('id'),
      title: field<String>('title'),
      description: field<String>('description'),
      price: field<int>('price'),
      categoryId: field<String>('category_id'),
      condition: conditionFromJson(field<String>('condition')),
      wilayaId: field<String>('wilaya_id'),
      sellerId: field<String>('seller_id'),
      openToOffers: field<bool>('open_to_offers'),
      status: statusFromJson(field<String>('status')),
      photoCount: field<int>('photo_count'),
      imageRefs: [for (final r in field<List<dynamic>>('image_refs')) r as String],
      attributes: [for (final a in field<List<dynamic>>('attributes')) attributeFromJson(a as Map<String, dynamic>)],
      createdAt: createdAt.toUtc(),
      // Absent from the answers of a backend without accounts (Sprint 1).
      seller: json['seller'] == null ? null : PublicUserDto.fromJson(field<Map<String, dynamic>>('seller')),
      favouriteCount: json['favourite_count'] as int? ?? 0,
      stock: _stockFromJson(json),
      variants: [for (final v in json['variants'] as List<dynamic>? ?? const []) _variantFromJson(v as Map<String, dynamic>)],
    );
  }

  final int id;
  final String title;
  final String description;
  final int price;
  final String categoryId;
  final ItemCondition condition;
  final String wilayaId;
  final String sellerId;
  final bool openToOffers;
  final ListingStatus status;
  final int photoCount;
  final List<String> imageRefs;
  final List<ListingAttribute> attributes;
  final DateTime createdAt;
  final PublicUserDto? seller;
  final int favouriteCount;

  /// Null from a backend that does not count units.
  final ListingStock? stock;
  final List<ListingVariant> variants;

  static const _levels = {
    'available': StockLevel.available,
    'few_left': StockLevel.fewLeft,
    'last_item': StockLevel.lastItem,
    'reserved': StockLevel.reserved,
    'sold_out': StockLevel.soldOut,
    'removed': StockLevel.removed,
  };

  static ListingStock? _stockFromJson(Map<String, dynamic> json) {
    if (json['available_quantity'] == null) return null;
    final available = json['available_quantity'] as int;
    return ListingStock(
      initial: json['initial_quantity'] as int,
      total: json['quantity'] as int,
      available: available,
      reserved: json['reserved_quantity'] as int,
      sold: json['sold_quantity'] as int,
      level: _levels[json['availability']] ?? (available > 0 ? StockLevel.available : StockLevel.soldOut),
    );
  }

  static ListingVariant _variantFromJson(Map<String, dynamic> json) => ListingVariant(
        id: json['id'] as int,
        choice: choiceFromJson(json),
        stock: _stockFromJson({...json, 'initial_quantity': json['quantity']})!,
      );

  /// `{"size": …, "color": …}`, each in three languages or null.
  static VariantChoice choiceFromJson(Map<String, dynamic> json) {
    LocalizedText? text(String key) => json[key] == null ? null : _textFromJson(json[key] as Map<String, dynamic>);
    return VariantChoice(size: text('size'), color: text('color'));
  }

  static VariantChoice? choiceOrNull(Object? json) => json == null ? null : choiceFromJson(json as Map<String, dynamic>);

  static Map<String, Object> choiceToJson(VariantChoice c) => {
        if (c.size case final size?) 'size': _text(size),
        if (c.color case final color?) 'color': _text(color),
      };

  /// App-side id of a backend listing. The prefix keeps it apart from the
  /// mock listings ('l1'…) and from local drafts.
  static String appId(int serverId) => 'srv$serverId';

  /// The backend's number of a listing, null for one that is only local.
  static int? serverId(String appId) => appId.startsWith('srv') ? int.tryParse(appId.substring(3)) : null;

  /// The app model, as every existing screen expects it. Fields the backend
  /// does not know yet get the same values a locally published listing had:
  /// price guidance from the category and distance 0. The subtitle lists the
  /// first category details ("M · Zara"), like the mock catalogue, or the
  /// condition when there are none.
  Listing toListing({required DateTime now}) {
    final (low, high) = SellFormConfig.typicalRange(categoryId);
    final text = LocalizedText.all(title);
    return Listing(
      id: appId(id),
      catalogueNo: id,
      categoryId: categoryId,
      title: text,
      subtitle: _subtitle([for (final a in attributes) if (!CategoryCatalog.isSection(categoryId, a)) a]) ?? condition.label,
      price: price,
      condition: condition,
      wilayaId: wilayaId,
      distanceKm: 0,
      sellerId: sellerId,
      status: status,
      description: description.trim().isEmpty ? text : LocalizedText.all(description),
      priceRange: PriceRange(low, high, 0),
      postedDaysAgo: math.max(0, now.toUtc().difference(createdAt).inDays),
      attributes: attributes,
      photoCount: photoCount,
      openToOffers: openToOffers,
      publishedAt: createdAt,
      savedCount: favouriteCount,
      stock: stock,
      variants: variants,
      // Only secure URLs are shown (the backend accepts nothing else).
      imageUrls: [for (final r in imageRefs) if (r.startsWith('https://')) r],
    );
  }

  static LocalizedText? _subtitle(List<ListingAttribute> attrs) {
    if (attrs.isEmpty) return null;
    final parts = attrs.take(2).map((a) => a.value);
    return LocalizedText(
      parts.map((p) => p.en).join(' · '),
      parts.map((p) => p.fr).join(' · '),
      parts.map((p) => p.ar).join(' · '),
    );
  }

  // ---- enum and nested-object mapping (shared with the request body) ----

  static const _conditions = {
    ItemCondition.newWithTags: 'new_with_tags',
    ItemCondition.likeNew: 'like_new',
    ItemCondition.veryGood: 'very_good',
    ItemCondition.good: 'good',
    ItemCondition.fair: 'fair',
  };

  static String conditionToJson(ItemCondition c) => _conditions[c]!;

  static ItemCondition conditionFromJson(String v) => _conditions.entries
      .firstWhere((e) => e.value == v, orElse: () => throw FormatException('Unknown condition', v))
      .key;

  static ListingStatus statusFromJson(String v) =>
      ListingStatus.values.firstWhere((s) => s.name == v, orElse: () => throw FormatException('Unknown status', v));

  static Map<String, String> _text(LocalizedText t) => {'en': t.en, 'fr': t.fr, 'ar': t.ar};

  static LocalizedText _textFromJson(Map<String, dynamic> j) =>
      LocalizedText(j['en'] as String, j['fr'] as String, j['ar'] as String);

  static ListingAttribute attributeFromJson(Map<String, dynamic> j) => ListingAttribute(
        _textFromJson(j['label'] as Map<String, dynamic>),
        _textFromJson(j['value'] as Map<String, dynamic>),
      );

  static List<Map<String, Map<String, String>>> attributesToJson(List<ListingAttribute> attributes) =>
      [for (final a in attributes) {'label': _text(a.label), 'value': _text(a.value)}];

  /// Body of `POST /listings`.
  static Map<String, dynamic> createBody(NewListing l) => {
        'title': l.title,
        'description': l.description,
        'price': l.price,
        'category_id': l.categoryId,
        'condition': conditionToJson(l.condition),
        'wilaya_id': l.wilayaId,
        'seller_id': l.sellerId,
        'open_to_offers': l.openToOffers,
        'photo_count': l.photoCount,
        // One unit is what the backend assumes, also one that knows no other.
        if (l.quantity != 1 && l.variants.isEmpty) 'quantity': l.quantity,
        if (l.variants.isNotEmpty) 'variants': [for (final v in l.variants) {...choiceToJson(v.choice), 'quantity': v.quantity}],
        if (l.imageRefs.isNotEmpty) 'image_refs': l.imageRefs,
        'attributes': attributesToJson(l.attributes),
      };
}
