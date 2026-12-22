import '../models/user_profile.dart';
import 'json_fields.dart';

/// A member as the backend shows them to everyone (`PublicUser`, and
/// `PublicProfile` with the counts).
class PublicUserDto {
  const PublicUserDto({
    required this.id,
    required this.username,
    required this.displayName,
    required this.avatarUrl,
    required this.wilayaId,
    required this.bio,
    required this.memberSince,
    required this.rating,
    required this.reviewCount,
    required this.handoverCount,
    this.ratingCounts = const {},
    this.soldCount = 0,
  });

  factory PublicUserDto.fromJson(Map<String, dynamic> json) => PublicUserDto(
        id: json.read<int>('id'),
        username: json.read<String>('username'),
        displayName: json.read<String>('display_name'),
        avatarUrl: json.read<String?>('avatar_url'),
        wilayaId: json.read<String>('wilaya_id'),
        bio: json.read<String>('bio'),
        memberSince: json.date('member_since'),
        rating: json.read<num?>('rating')?.toDouble(),
        reviewCount: json.read<int>('review_count'),
        handoverCount: json.read<int>('handover_count'),
        ratingCounts: {
          for (final e in (json.read<Map<String, dynamic>?>('rating_counts') ?? const {}).entries) int.parse(e.key): e.value as int,
        },
        soldCount: json.read<int?>('sold_count') ?? 0,
      );

  final int id;
  final String username;
  final String displayName;
  final String? avatarUrl;
  final String wilayaId;
  final String bio;
  final DateTime memberSince;
  final double? rating;
  final int reviewCount;
  final int handoverCount;
  final Map<int, int> ratingCounts;
  final int soldCount;

  /// The app model. [id] is the app-side id, see `AccountIds`.
  UserProfile toProfile(String id) => UserProfile(
        id: id,
        name: displayName,
        avatar: avatarUrl ?? '',
        wilayaId: wilayaId,
        memberSince: memberSince.toLocal().year,
        handovers: handoverCount,
        rating: rating ?? 0,
        reviewCount: reviewCount,
        responseTime: '',
        username: username,
        bio: bio,
        ratingCounts: ratingCounts,
        soldCount: soldCount,
      );
}

/// My account: the public profile plus what only I may see.
class MeDto {
  const MeDto({
    required this.profile,
    required this.email,
    required this.contactPolicy,
    required this.mutedChannels,
    required this.quietHours,
    required this.language,
    required this.json,
  });

  factory MeDto.fromJson(Map<String, dynamic> json) => MeDto(
        profile: PublicUserDto.fromJson(json),
        email: json.read<String>('email'),
        contactPolicy: json.read<String>('contact_policy'),
        mutedChannels: {for (final c in json.read<List<dynamic>>('muted_channels')) c as String},
        quietHours: json.read<bool>('quiet_hours'),
        language: json.read<String>('language'),
        json: json,
      );

  final PublicUserDto profile;
  final String email;
  final String contactPolicy;
  final Set<String> mutedChannels;
  final bool quietHours;

  /// Language of the push notifications.
  final String language;

  /// The answer as received, kept on the phone so that the next launch
  /// shows the account before the server has answered.
  final Map<String, dynamic> json;
}

/// Answer to a registration or a sign-in.
class AuthResultDto {
  const AuthResultDto({required this.token, required this.user});

  factory AuthResultDto.fromJson(Map<String, dynamic> json) =>
      AuthResultDto(token: json.read<String>('token'), user: MeDto.fromJson(json.object('user')));

  final String token;
  final MeDto user;
}

/// Links the account numbers of the backend to the ids the screens use:
/// the signed-in person is always `me`, anybody else is `u<number>`.
class AccountIds {
  static const me = 'me';

  /// Number of the signed-in account, null when signed out.
  int? myNumber;

  String of(int number) => number == myNumber ? me : 'u$number';

  /// The account number behind an app-side id, null for unknown ones.
  int? numberOf(String id) => id == me ? myNumber : (id.startsWith('u') ? int.tryParse(id.substring(1)) : null);
}
