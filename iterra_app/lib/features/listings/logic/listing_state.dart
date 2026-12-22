import '../../../data/models/listing.dart';
import '../../../data/remote/api_exception.dart';

/// State of the backend listing feed, emitted by the ListingCubit.
sealed class ListingState {
  const ListingState();

  /// The listings to show in this state (the previous ones while reloading
  /// or after a failed reload, so the feed does not flash empty).
  List<Listing> get listings;
}

/// Nothing requested yet.
final class ListingInitial extends ListingState {
  const ListingInitial();

  @override
  List<Listing> get listings => const [];
}

/// A request is running.
final class ListingLoading extends ListingState {
  const ListingLoading({this.previous = const []});

  final List<Listing> previous;

  @override
  List<Listing> get listings => previous;
}

/// The backend answered. [listings] may be empty.
final class ListingLoaded extends ListingState {
  const ListingLoaded(this.listings);

  @override
  final List<Listing> listings;
}

/// The request failed. [kind] chooses the message shown to the user.
final class ListingFailure extends ListingState {
  const ListingFailure(this.kind, this.message, {this.previous = const []});

  final ApiErrorKind kind;

  /// Technical detail (logs, tests).
  final String message;
  final List<Listing> previous;

  @override
  List<Listing> get listings => previous;
}

/// Outcome of ListingCubit.publish: a status plus what the caller needs
/// (the stored listing, or why it failed), as in the lecture's ReturnResult.
sealed class PublishResult {
  const PublishResult();
}

final class PublishSuccess extends PublishResult {
  const PublishSuccess(this.listing);
  final Listing listing;
}

final class PublishFailure extends PublishResult {
  const PublishFailure(this.kind, this.message, {this.code});
  final ApiErrorKind kind;
  final String message;

  /// The backend's name for the refusal, see `ApiException.code`.
  final String? code;
}
