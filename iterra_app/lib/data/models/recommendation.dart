/// Why an item was picked. Only my own activity is ever named, never another
/// person.
enum PickReason {
  liked('liked'),
  saved('saved'),
  purchased('purchased'),
  viewed('viewed'),
  searched('searched'),
  section('section'),
  similarPeople('similar_people'),
  interests('interests'),
  wilaya('wilaya'),
  popular('popular'),
  fresh('new'),
  discovery('discovery');

  const PickReason(this.wire);
  final String wire;

  /// A reason of a newer backend is left out rather than guessed.
  static PickReason? of(String? wire) => values.where((r) => r.wire == wire).firstOrNull;
}

/// One item of "Picked for you". The listing itself is in the repository.
class Pick {
  const Pick(this.listingId, this.reason);
  final String listingId;
  final PickReason? reason;
}

/// What I answer to a recommendation.
enum PickFeedback {
  notInterested('not_interested'),
  more('more'),
  less('less');

  const PickFeedback(this.wire);
  final String wire;
}

/// How close a similar item is.
enum SimilarTier {
  veryClose('very_close'),
  strong('strong'),
  related('related'),
  broader('broader');

  const SimilarTier(this.wire);
  final String wire;

  static SimilarTier of(String? wire) => values.firstWhere((t) => t.wire == wire, orElse: () => broader);

  /// Comparable enough to be an alternative to the item itself.
  bool get isClose => this == veryClose || this == strong;
}

class SimilarItem {
  const SimilarItem(this.listingId, this.tier);
  final String listingId;
  final SimilarTier tier;
}

class SimilarItems {
  const SimilarItems({this.items = const [], this.total = 0, this.hasSize = false});

  /// Closest first.
  final List<SimilarItem> items;
  final int total;

  /// Only the same size can be asked for.
  final bool hasSize;
}
