import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/listing_api_service.dart';
import 'package:iterra/data/remote/listing_dto.dart';

/// In-memory stand-in for the Iterra backend, so tests never use the network.
/// Set [failWith] to make every call fail with that error. Like the real
/// backend, a listing sent again with the same publish key (Idempotency-Key)
/// returns the one stored the first time. [loseNextAnswer] stores the next
/// listing but fails the call, as when the answer is lost on the way back.
class FakeListingApiService implements ListingApiService {
  FakeListingApiService({List<ListingDto>? seed}) : _stored = [...?seed];

  final List<ListingDto> _stored;
  ApiException? failWith;
  int fetchCalls = 0;
  final List<NewListing> created = [];
  bool closed = false;
  bool loseNextAnswer = false;
  final Map<String, ListingDto> _byKey = {};
  int _nextId = 1;

  /// Listings stored (a replayed key does not add one).
  List<ListingDto> get stored => List.unmodifiable(_stored);

  @override
  Future<List<ListingDto>> fetchListings() async {
    fetchCalls++;
    if (failWith case final e?) throw e;
    return List.of(_stored.reversed);
  }

  @override
  Future<ListingDto> createListing(NewListing listing) async {
    if (failWith case final e?) throw e;
    if (listing.publishKey case final key? when _byKey.containsKey(key)) return _byKey[key]!;
    created.add(listing);
    final dto = ListingDto(
      id: _nextId++,
      title: listing.title,
      description: listing.description,
      price: listing.price,
      categoryId: listing.categoryId,
      condition: listing.condition,
      wilayaId: listing.wilayaId,
      sellerId: listing.sellerId,
      openToOffers: listing.openToOffers,
      status: .active,
      photoCount: listing.photoCount,
      imageRefs: listing.imageRefs,
      attributes: listing.attributes,
      createdAt: DateTime.now().toUtc(),
    );
    _stored.add(dto);
    if (listing.publishKey case final key?) _byKey[key] = dto;
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const ApiException(ApiErrorKind.timeout, 'stored, but the answer was lost');
    }
    return dto;
  }

  @override
  void close() => closed = true;
}
