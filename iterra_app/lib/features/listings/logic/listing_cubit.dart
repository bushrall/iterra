import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/new_listing.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/repositories/listing_repository.dart';
import 'listing_state.dart';

export 'listing_state.dart';

/// Business logic of the backend listing feed:
/// UI → ListingCubit → ListingRepository → ListingApiService → FastAPI → SQLite.
///
/// The cubit never builds HTTP requests or parses JSON; it asks the
/// repository and turns the outcome into states.
class ListingCubit extends Cubit<ListingState> {
  ListingCubit(this._repository) : super(const ListingInitial());

  final ListingRepository _repository;

  /// Loads the listings: emits [ListingLoading], then [ListingLoaded] or
  /// [ListingFailure].
  Future<void> load() async {
    _emit(ListingLoading(previous: state.listings));
    try {
      final items = await _repository.fetchListings();
      _emit(ListingLoaded(items));
    } on ApiException catch (e) {
      _emit(ListingFailure(e.kind, e.message, previous: state.listings));
    }
  }

  /// Publishes [listing] through the repository, then refreshes the feed.
  /// The feed state is only changed by the refresh; the result tells the
  /// caller (the sell flow) whether the listing was stored.
  Future<PublishResult> publish(NewListing listing) async {
    try {
      final created = await _repository.publishListing(listing);
      await load();
      return PublishSuccess(created);
    } on ApiException catch (e) {
      return PublishFailure(e.kind, e.message, code: e.code);
    }
  }

  void _emit(ListingState s) {
    if (!isClosed) emit(s);
  }
}
