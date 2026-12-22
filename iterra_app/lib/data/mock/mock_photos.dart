import '../models/listing.dart';

/// Product photographs of the mock catalogue (`assets/images/products/`),
/// used by the editorial design. Three photos per item, keyed by listing id.
///
/// Listings without photos here (items published to the backend, which
/// stores no images in Sprint 1, and new drafts) fall back to a tinted
/// category plate, as in the original design.
abstract final class MockPhotos {
  static const _dir = 'assets/images/products';

  static const _keys = <String, String>{
    'l01': 'coat',
    'l02': 'iph11',
    'l03': 'hobo',
    'l04': 'canon',
    'l05': 'desk',
    'l06': 'field',
    'l07': 'pocket',
    'l08': 'boots',
    'l09': 'stool',
    'l10': 'sunnies',
    'l11': 'wrap',
    'l12': 'awatch',
    'l13': 'teaset',
    'l14': 'brogue',
    'l15': 'parka',
    'l16': 'mon24',
    'l17': 'hat',
    'l18': 'ps4',
    'l19': 'planters',
    'l20': 'pack',
    'l21': 'dress',
    'l22': 'earrings',
    'l23': 'chore',
    'l24': 'fortuner',
    'l25': 'cup',
    'l26': 'biker',
    'l27': 'books',
    'l28': 'scarf',
    'l29': 'belt',
    'l30': 'chinos',
  };

  /// Asset paths of the photos of [listingId] (empty when it has none).
  static List<String> forId(String listingId) {
    final key = _keys[listingId];
    if (key == null) return const [];
    return [for (var i = 1; i <= 3; i++) '$_dir/$key-$i.jpg'];
  }

  static List<String> of(Listing listing) => forId(listing.id);

  /// The cover photo, or null.
  static String? cover(Listing listing) {
    final p = of(listing);
    return p.isEmpty ? null : p.first;
  }
}
