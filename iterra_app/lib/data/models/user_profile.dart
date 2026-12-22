/// A member of the marketplace (seller or buyer).
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.avatar,
    required this.wilayaId,
    required this.memberSince,
    required this.handovers,
    required this.rating,
    required this.reviewCount,
    this.responseTime = '~1 h',
    this.replyRate,
    this.username = '',
    this.bio = '',
    this.ratingCounts = const {},
    this.soldCount = 0,
  });

  /// Stands in for a member whose profile is not loaded, or was closed.
  const UserProfile.unknown(this.id)
      : name = '',
        avatar = '',
        wilayaId = 'alger',
        memberSince = 0,
        handovers = 0,
        rating = 0,
        reviewCount = 0,
        responseTime = '',
        replyRate = null,
        username = '',
        bio = '',
        ratingCounts = const {},
        soldCount = 0;

  final String id;
  final String name;

  /// Profile photo: an asset path (demo) or an https address. Empty: none.
  final String avatar;
  final String wilayaId;
  final int memberSince;
  final int handovers;
  final double rating;
  final int reviewCount;
  /// Usual time to answer. Empty when unknown.
  final String responseTime;

  /// Share of conversations answered, in percent. Null when unknown.
  /// Comes with the profile, like [rating]; it cannot be worked out on the
  /// device because it needs the member's whole message history.
  final int? replyRate;

  /// Public handle, without the @. Empty in the demo data.
  final String username;

  /// Short public description.
  final String bio;

  /// Number of verified reviews for each rating from 1 to 5. Empty when
  /// unknown.
  final Map<int, int> ratingCounts;
  final int soldCount;

  String get firstName => name.split(' ').first;

  /// "4.8", or a dash before the first review.
  String get ratingText => reviewCount == 0 ? '—' : rating.toStringAsFixed(1);

  UserProfile copyWith({String? name, Map<int, int>? ratingCounts, int? soldCount}) => UserProfile(
        id: id,
        name: name ?? this.name,
        avatar: avatar,
        wilayaId: wilayaId,
        memberSince: memberSince,
        handovers: handovers,
        rating: rating,
        reviewCount: reviewCount,
        responseTime: responseTime,
        replyRate: replyRate,
        username: username,
        bio: bio,
        ratingCounts: ratingCounts ?? this.ratingCounts,
        soldCount: soldCount ?? this.soldCount,
      );
  bool get isVerified => handovers > 0;
}
