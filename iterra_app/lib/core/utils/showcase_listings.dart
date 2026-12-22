import '../../data/mock/mock_listings.dart';
import '../../data/models/listing.dart';

/// The bundled catalogue photographs that decorate Welcome and Log in.
/// They are artwork: shown before anybody is signed in, never as items for
/// sale.
List<Listing> showcaseListings(List<String> ids) => [for (final id in ids) ...mockListings.where((l) => l.id == id)];
