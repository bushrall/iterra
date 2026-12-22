import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../models/search_filters.dart';
import 'account_dto.dart';
import 'api_exception.dart';
import 'deal_dto.dart';
import 'json_fields.dart';
import 'listing_dto.dart';
import 'transient_retry.dart';

/// HTTP access to accounts, profiles, chat, deals and notifications.
/// (Publishing keeps its own service, `ListingApiService`, and photos
/// theirs, `ImageUploadApi`.)
///
/// Every failure comes out as an [ApiException]. The session token is added
/// by the [http.Client] given here (an `AuthClient` in the app).
///
/// Reading is retried while the server wakes up, see [RetryPolicy]. So are
/// the actions the backend accepts twice without repeating them: they carry
/// a client id, or set a state that is already set.
class IterraApi {
  IterraApi({required this._client, String? baseUrl, Duration? timeout, this._retry = RetryPolicy.coldStart})
      : _baseUrl = ApiConfig.normalize(baseUrl ?? ApiConfig.baseUrl),
        _timeout = timeout ?? ApiConfig.requestTimeout;

  final http.Client _client;
  final String _baseUrl;
  final Duration _timeout;
  final RetryPolicy _retry;

  // ---- account ----
  Future<AuthResultDto> register({
    required String email,
    required String password,
    required String displayName,
    required String wilayaId,
    required String language,
  }) async {
    // Creating an account is not repeatable. Waking the server first keeps
    // a slow start from looking like a failed registration.
    await _call('GET', '/health');
    return _object(
      'POST',
      '/auth/register',
      AuthResultDto.fromJson,
      body: {'email': email, 'password': password, 'display_name': displayName, 'wilaya_id': wilayaId, 'language': language},
      repeatable: false,
    );
  }

  Future<AuthResultDto> login(String email, String password) =>
      _object('POST', '/auth/login', AuthResultDto.fromJson, body: {'email': email, 'password': password});

  Future<void> logout() => _call('POST', '/auth/logout', repeatable: false);

  Future<void> changePassword({required String current, required String next}) =>
      _call('POST', '/auth/password', body: {'current_password': current, 'new_password': next}, repeatable: false);

  Future<MeDto> me() => _object('GET', '/me', MeDto.fromJson);

  /// [changes]: the fields of `ProfileUpdate` to change.
  Future<MeDto> updateMe(Map<String, Object?> changes) => _object('PATCH', '/me', MeDto.fromJson, body: changes);

  Future<void> deleteAccount(String password) => _call('POST', '/me/delete', body: {'password': password}, repeatable: false);

  // ---- people ----
  Future<PublicUserDto> user(int id) => _object('GET', '/users/$id', PublicUserDto.fromJson);

  Future<List<ListingDto>> userListings(int id) async {
    final page = await _call('GET', '/users/$id/listings');
    return _parse(() => (page as Map<String, dynamic>).list('items', ListingDto.fromJson));
  }

  Future<List<ReviewDto>> userReviews(int id) => _list('/users/$id/reviews', ReviewDto.fromJson);

  Future<List<PublicUserDto>> blockedUsers() => _list('/me/blocks', PublicUserDto.fromJson);

  Future<void> setBlocked(int userId, bool blocked) => _call(blocked ? 'PUT' : 'DELETE', '/me/blocks/$userId');

  // ---- listings ----
  /// One page of the items for sale. [total] counts every match.
  Future<({List<ListingDto> items, int total})> listings({SearchFilters filters = const SearchFilters(), int offset = 0, int limit = 100}) async {
    final page = await _call('GET', '/listings', query: {
      'limit': ['$limit'],
      'offset': ['$offset'],
      if (filters.query.trim().isNotEmpty) 'q': [filters.query.trim()],
      if (filters.categoryId != null) 'category_id': [filters.categoryId!],
      if (filters.wilayas.isNotEmpty) 'wilaya_id': [...filters.wilayas],
      if (filters.conditions.isNotEmpty) 'condition': [for (final c in filters.conditions) ListingDto.conditionToJson(c)],
      if (filters.minPrice > 0) 'min_price': ['${filters.minPrice}'],
      if (filters.maxPrice < SearchFilters.maxPriceLimit) 'max_price': ['${filters.maxPrice}'],
      'sort': [
        switch (filters.sort) {
          SortOrder.priceLow => 'price_low',
          SortOrder.priceHigh => 'price_high',
          SortOrder.nearest || SortOrder.newest => 'newest',
        },
      ],
    });
    return _parse(() {
      final json = page as Map<String, dynamic>;
      return (items: json.list('items', ListingDto.fromJson), total: json.read<int>('total'));
    });
  }

  Future<ListingDto> listing(int id) => _object('GET', '/listings/$id', ListingDto.fromJson);

  /// [changes]: the fields of `ListingUpdate` to change.
  Future<ListingDto> updateListing(int id, Map<String, Object?> changes) =>
      _object('PATCH', '/listings/$id', ListingDto.fromJson, body: changes);

  Future<void> removeListing(int id) => _call('DELETE', '/listings/$id', repeatable: false);

  Future<List<ListingDto>> myListings() => _list('/me/listings', ListingDto.fromJson);

  Future<List<ListingDto>> favourites() => _list('/me/favourites', ListingDto.fromJson);

  Future<void> setFavourite(int listingId, bool saved) => _call(saved ? 'PUT' : 'DELETE', '/me/favourites/$listingId');

  // ---- chat ----
  Future<List<ConversationDto>> conversations() => _list('/conversations', ConversationDto.fromJson);

  Future<SnapshotDto> openConversation(int listingId) => _snapshot('POST', '/conversations', body: {'listing_id': listingId});

  Future<SnapshotDto> conversation(int id, {int? afterId, int? beforeId}) => _snapshot('GET', '/conversations/$id', query: {
        if (afterId != null) 'after_id': ['$afterId'],
        if (beforeId != null) 'before_id': ['$beforeId'],
      });

  Future<SnapshotDto> sendText(int conversationId, String text, {required String clientId}) =>
      _snapshot('POST', '/conversations/$conversationId/messages', body: {'text': text, 'client_id': clientId});

  Future<SnapshotDto> sendPhoto(int conversationId, String imageUrl, {required String clientId}) =>
      _snapshot('POST', '/conversations/$conversationId/messages', body: {'image_url': imageUrl, 'client_id': clientId});

  Future<void> markRead(int conversationId, int messageId) =>
      _call('POST', '/conversations/$conversationId/read', body: {'message_id': messageId});

  // ---- deals ----
  Future<SnapshotDto> makeOffer(int conversationId, int amount, {required String clientId}) =>
      _snapshot('POST', '/conversations/$conversationId/offers', body: {'amount': amount, 'client_id': clientId});

  Future<SnapshotDto> counterOffer(int offerId, int amount, {required String clientId}) =>
      _snapshot('POST', '/offers/$offerId/counter', body: {'amount': amount, 'client_id': clientId});

  /// [answer]: accept, decline or withdraw.
  Future<SnapshotDto> answerOffer(int offerId, String answer) => _snapshot('POST', '/offers/$offerId/$answer');

  Future<SnapshotDto> reserve(int conversationId) => _snapshot('POST', '/conversations/$conversationId/reservation');

  Future<SnapshotDto> cancelReservation(int reservationId) => _snapshot('POST', '/reservations/$reservationId/cancel');

  Future<SnapshotDto> suggestMeeting(int reservationId, {required String place, required DateTime at}) =>
      _snapshot('POST', '/reservations/$reservationId/meetings', body: {'place': place, 'starts_at': at.toUtc().toIso8601String()});

  Future<SnapshotDto> answerMeeting(int meetingId, {required bool agree}) =>
      _snapshot('POST', '/meetings/$meetingId/${agree ? 'agree' : 'decline'}');

  Future<HandoverCodeDto> issueHandoverCode(int reservationId) =>
      _object('POST', '/reservations/$reservationId/handover-code', HandoverCodeDto.fromJson);

  /// Sent once: each wrong code costs an attempt.
  Future<SnapshotDto> confirmHandover(int reservationId, String code) =>
      _snapshot('POST', '/reservations/$reservationId/handover-confirm', body: {'code': code}, repeatable: false);

  Future<ReviewDto> review(int handoverId, {required int rating, required String comment}) =>
      _object('POST', '/handovers/$handoverId/review', ReviewDto.fromJson, body: {'rating': rating, 'comment': comment}, repeatable: false);

  // ---- my activity ----
  Future<List<ReservationDto>> myReservations() => _list('/me/reservations', ReservationDto.fromJson);

  Future<List<HandoverDto>> myHandovers() => _list('/me/handovers', HandoverDto.fromJson);

  Future<List<ReportDto>> myReports() => _list('/me/reports', ReportDto.fromJson);

  Future<ReportDto> report({required String target, required String reason, int? listingId, int? userId, String details = ''}) => _object(
        'POST',
        '/me/reports',
        ReportDto.fromJson,
        body: {'target': target, 'reason': reason, 'listing_id': ?listingId, 'user_id': ?userId, 'details': details},
        repeatable: false,
      );

  Future<List<NotificationDto>> notifications() async {
    final page = await _call('GET', '/me/notifications', query: {
      'limit': ['100'],
    });
    return _parse(() => (page as Map<String, dynamic>).list('items', NotificationDto.fromJson));
  }

  /// Marks [ids] as read, or everything when null.
  Future<void> markNotificationsRead([List<int>? ids]) => _call('POST', '/me/notifications/read', body: {'ids': ?ids});

  Future<void> registerDevice(String token, {required String platform}) =>
      _call('PUT', '/me/devices', body: {'token': token, 'platform': platform});

  // ---- transport ----
  Future<SnapshotDto> _snapshot(String method, String path,
          {Map<String, Object?>? body, Map<String, List<String>>? query, bool repeatable = true}) =>
      _object(method, path, SnapshotDto.fromJson, body: body, query: query, repeatable: repeatable);

  Future<T> _object<T>(String method, String path, T Function(Map<String, dynamic>) parse,
      {Map<String, Object?>? body, Map<String, List<String>>? query, bool repeatable = true}) async {
    final json = await _call(method, path, body: body, query: query, repeatable: repeatable);
    return _parse(() => parse(json as Map<String, dynamic>));
  }

  Future<List<T>> _list<T>(String path, T Function(Map<String, dynamic>) parse) async {
    final json = await _call('GET', path);
    return _parse(() => [for (final e in json as List<dynamic>) parse(e as Map<String, dynamic>)]);
  }

  Future<Object?> _call(String method, String path,
      {Map<String, Object?>? body, Map<String, List<String>>? query, bool repeatable = true}) {
    final uri = Uri.parse('$_baseUrl$path').replace(queryParameters: query == null || query.isEmpty ? null : query);
    if (!repeatable) return _send(method, uri, body, _timeout * 3);
    return _retry.run(_timeout, (_, timeout) => _send(method, uri, body, timeout));
  }

  Future<Object?> _send(String method, Uri uri, Map<String, Object?>? body, Duration timeout) async {
    final request = http.Request(method, uri)..headers['accept'] = 'application/json';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await _client.send(request).then(http.Response.fromStream).timeout(timeout);
    } on TimeoutException {
      throw ApiException(ApiErrorKind.timeout, 'No answer from $_baseUrl within ${timeout.inSeconds} s');
    } on SocketException catch (e) {
      throw ApiException(ApiErrorKind.network, 'Cannot reach $_baseUrl: ${e.message}');
    } on http.ClientException catch (e) {
      throw ApiException(ApiErrorKind.network, 'Cannot reach $_baseUrl: ${e.message}');
    }
    if (response.statusCode < 200 || response.statusCode > 299) throw ApiException.fromResponse(response);
    if (response.bodyBytes.isEmpty) return null;
    return _parse(() => jsonDecode(utf8.decode(response.bodyBytes)));
  }

  static T _parse<T>(T Function() f) {
    try {
      return f();
    } on FormatException catch (e) {
      throw ApiException(ApiErrorKind.badResponse, 'Unexpected response: ${e.message}');
    } on TypeError catch (e) {
      throw ApiException(ApiErrorKind.badResponse, 'Unexpected response: $e');
    }
  }
}
