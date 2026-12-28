import 'package:flutter/foundation.dart';

import '../../core/l10n/localized_text.dart';
import '../../core/utils/formatters.dart';
import '../mock/mock_reviews.dart';
import '../mock/mock_users.dart';
import '../models/review.dart';
import '../models/user_profile.dart';
import '../remote/account_dto.dart';
import '../remote/deal_dto.dart';
import '../remote/iterra_api.dart';

/// Members and their reviews, kept in memory. Notifies listeners when a
/// profile arrives or changes.
///
/// The default constructor holds the demo members. [UserRepository.live]
/// starts empty and fills up with the members the backend mentions.
class UserRepository extends ChangeNotifier {
  UserRepository()
      : _reviews = [...mockReviews],
        _users = {...mockUsers},
        _api = null,
        _ids = AccountIds();

  UserRepository.live(IterraApi this._api, this._ids)
      : _reviews = [],
        _users = {};

  final List<Review> _reviews;
  final Map<String, UserProfile> _users;
  final IterraApi? _api;
  final AccountIds _ids;

  static const meId = 'me';

  UserProfile get me => _users[meId] ?? const UserProfile.unknown(meId);

  UserProfile byId(String id) => _users[id] ?? (_api == null ? _users['u1']! : UserProfile.unknown(id));

  /// Keeps what the backend just said about a member; returns their app id.
  /// The short card that comes with a listing or a chat has no rating
  /// details, so the ones already known are kept.
  String put(PublicUserDto user) {
    final id = _ids.of(user.id);
    final known = _users[id];
    final fresh = user.toProfile(id);
    _users[id] = known == null || fresh.ratingCounts.isNotEmpty || fresh.reviewCount != known.reviewCount
        ? fresh
        : fresh.copyWith(ratingCounts: known.ratingCounts, soldCount: known.soldCount);
    if (known == null || known.name != fresh.name || known.avatar != fresh.avatar || known.bio != fresh.bio || known.username != fresh.username || known.wilayaId != fresh.wilayaId || known.reviewCount != fresh.reviewCount || fresh.ratingCounts.isNotEmpty) {
      notifyListeners();
    }
    return id;
  }

  /// Loads the full profile of [id] and the reviews about them. Throws an
  /// ApiException when the backend cannot be used or the account is gone.
  Future<void> load(String id) async {
    final api = _api;
    final number = _ids.numberOf(id);
    if (api == null || number == null) return;
    final (profile, reviews) = await (api.user(number), api.userReviews(number)).wait.catchError(
      // Both calls fail for the same reason: report the first one.
      (Object e) => throw (e as ParallelWaitError<dynamic, dynamic>).errors.$1?.error ?? e.errors.$2!.error,
      test: (e) => e is ParallelWaitError,
    );
    put(profile);
    _reviews
      ..removeWhere((r) => r.subjectId == id)
      ..addAll(reviews.map(_toReview));
    notifyListeners();
  }

  Review _toReview(ReviewDto r) => Review(
        authorId: put(r.author),
        subjectId: _ids.of(r.subjectId),
        stars: r.rating,
        date: Formatters.date(r.createdAt.toLocal()),
        handoverNo: r.handoverId,
        itemLabel: LocalizedText.all(r.itemTitle),
        text: LocalizedText.all(r.comment),
      );

  /// Forgets everybody (another account signs in, or nobody).
  void clear() {
    _users.clear();
    _reviews.clear();
    notifyListeners();
  }

  /// Reviews written about [userId], newest first.
  List<Review> reviewsAbout(String userId) => _reviews.where((r) => r.subjectId == userId).toList();

  /// Keeps my public name in line with the name given at registration.
  void renameMe(String name) {
    final n = name.trim();
    if (_api != null || n.isEmpty || n == me.name) return;
    _users[meId] = me.copyWith(name: n);
  }

  void addReview(Review review) => _reviews.insert(0, review);

  /// Percentage of reviews per star (5 → 1) for [userId], when it can be
  /// known from the data on the device:
  /// - every review is written here → counted from them;
  /// - the average is 5.0 → all five stars.
  /// Returns an empty map when the member has no reviews, and null when the
  /// split is unknown (only the average and count come with the profile).
  Map<int, int>? ratingDistribution(String userId) {
    final u = byId(userId);
    if (u.reviewCount == 0) return const {};
    if (u.ratingCounts.isNotEmpty) {
      return {for (var star = 5; star >= 1; star--) star: ((u.ratingCounts[star] ?? 0) * 100 / u.reviewCount).round()};
    }
    if (u.rating >= 5) return const {5: 100, 4: 0, 3: 0, 2: 0, 1: 0};
    final written = reviewsAbout(userId);
    if (written.length < u.reviewCount) return null;
    return {
      for (var star = 5; star >= 1; star--)
        star: (written.where((r) => r.stars == star).length * 100 / written.length).round(),
    };
  }
}
