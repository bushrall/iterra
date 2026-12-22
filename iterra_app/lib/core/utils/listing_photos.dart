import 'package:material_ui/material_ui.dart';

import '../../data/mock/mock_photos.dart';
import '../../data/models/listing.dart';
import 'cloudinary_urls.dart';

/// The photographs of a listing, in display order (cover first), for the
/// editorial design.
///
/// 1. Photos uploaded with the listing (secure Cloudinary URLs from the
///    backend, resized for display by [CloudinaryUrls.display]).
/// 2. Otherwise the bundled demo photos of the mock catalogue
///    ([MockPhotos], listings l01 to l30).
/// 3. Otherwise none: callers draw the category plate.
abstract final class ListingPhotos {
  static List<ImageProvider> of(Listing listing, {int width = 1080}) {
    if (listing.imageUrls.isNotEmpty) {
      return [for (final url in listing.imageUrls) NetworkImage(CloudinaryUrls.display(url, width: width))];
    }
    return [for (final asset in MockPhotos.of(listing)) AssetImage(asset)];
  }

  /// Number of pages in the photo pager / gallery (at least 1: the plate).
  static int pageCount(Listing listing) {
    if (listing.imageUrls.isNotEmpty) return listing.imageUrls.length;
    final mock = MockPhotos.of(listing).length;
    return mock == 0 ? 1 : mock;
  }
}
