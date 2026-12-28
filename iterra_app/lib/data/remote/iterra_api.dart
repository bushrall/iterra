import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../models/listing_draft.dart';
import '../models/search_filters.dart';
import '../models/recommendation.dart';
import '../models/variant.dart';
import 'account_dto.dart';
import 'api_exception.dart';
import 'deal_dto.dart';
import 'draft_dto.dart';
import 'json_fields.dart';
import 'listing_dto.dart';
import 'stock_dto.dart';
import 'taste_dto.dart';
import 'moderation_dto.dart';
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

  /// Which ways to sign in the server offers. A server from before these
  /// existed answers 404: only an e-mail and a password then.
  Future<AuthOptionsDto> authOptions() async {
    try {
      return await _object('GET', '/auth/options', AuthOptionsDto.fromJson);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const AuthOptionsDto();
      rethrow;
    }
  }

  /// Signs in with what Google says about the person. [password]: needed
  /// once, to link Google to an account that has a password.
  Future<AuthResultDto> google(String idToken, {String? password, required String wilayaId, required String language}) => _object(
        'POST',
        '/auth/google',
        AuthResultDto.fromJson,
        body: {'id_token': idToken, 'password': ?password, 'wilaya_id': wilayaId, 'language': language},
        repeatable: false,
      );

  Future<MeDto> linkGoogle(String idToken) => _object('PUT', '/me/google', MeDto.fromJson, body: {'id_token': idToken}, repeatable: false);

  Future<MeDto> unlinkGoogle() => _object('DELETE', '/me/google', MeDto.fromJson);

  Future<void> sendEmailCode() => _call('POST', '/auth/email/code', repeatable: false);

  /// Sent once: each wrong code costs an attempt.
  Future<MeDto> verifyEmail(String code) => _object('POST', '/auth/email/verify', MeDto.fromJson, body: {'code': code}, repeatable: false);

  Future<MeDto> correctEmail(String email, String password) =>
      _object('POST', '/auth/email/correct', MeDto.fromJson, body: {'email': email, 'password': password}, repeatable: false);

  /// Always succeeds: the server does not say whether the account exists.
  Future<void> forgotPassword(String email) => _call('POST', '/auth/password/forgot', body: {'email': email}, repeatable: false);

  Future<AuthResultDto> resetPassword({required String email, required String code, required String next}) => _object(
        'POST',
        '/auth/password/reset',
        AuthResultDto.fromJson,
        body: {'email': email, 'code': code, 'new_password': next},
        repeatable: false,
      );

  Future<void> logout() => _call('POST', '/auth/logout', repeatable: false);

  /// [googleIdToken] takes the place of the password for an account that has
  /// none yet.
  Future<void> changePassword({required String current, required String next, String? googleIdToken}) => _call(
        'POST',
        '/auth/password',
        body: {'current_password': current, 'new_password': next, 'google_id_token': ?googleIdToken},
        repeatable: false,
      );

  Future<MeDto> me() => _object('GET', '/me', MeDto.fromJson);

  /// [changes]: the fields of `ProfileUpdate` to change.
  Future<MeDto> updateMe(Map<String, Object?> changes) => _object('PATCH', '/me', MeDto.fromJson, body: changes);

  Future<void> deleteAccount(String password, {String? googleIdToken}) =>
      _call('POST', '/me/delete', body: {'password': password, 'google_id_token': ?googleIdToken}, repeatable: false);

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
      if (filters.hasMaxPrice) 'max_price': ['${filters.maxPrice}'],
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

  /// My stock and its history.
  Future<StockDto> stock(int listingId) => _object('GET', '/listings/$listingId/stock', StockDto.fromJson);

  /// [available]: units left for new buyers. [expected]: what I was looking
  /// at; refused (`stock_changed`) when it moved since.
  Future<StockDto> changeStock(int listingId, {required int available, required int expected, int? variantId}) => _object(
        'PUT',
        '/listings/$listingId/stock',
        StockDto.fromJson,
        body: {'available': available, 'expected': expected, 'variant_id': ?variantId},
      );

  /// Offers another size or color.
  Future<StockDto> addVariant(int listingId, VariantChoice choice, {required int quantity}) => _object(
        'POST',
        '/listings/$listingId/variants',
        StockDto.fromJson,
        body: {...ListingDto.choiceToJson(choice), 'quantity': quantity},
        repeatable: false,
      );

  Future<List<ListingDto>> myListings() => _list('/me/listings', ListingDto.fromJson);

  Future<List<ListingDto>> favourites() => _list('/me/favourites', ListingDto.fromJson);

  Future<void> setFavourite(int listingId, bool saved) => _call(saved ? 'PUT' : 'DELETE', '/me/favourites/$listingId');

  // ---- drafts ----
  Future<List<DraftDto>> drafts() async {
    final items = await _call('GET', '/me/drafts');
    return _parse(() => [for (final d in items as List<dynamic>) ?DraftDto.tryParse(d as Map<String, dynamic>)]);
  }

  /// Returns what the account keeps: a newer version when there is one. Null
  /// when this version of the app cannot read it.
  Future<DraftDto?> saveDraft(SavedDraft draft, {required DateTime editedAt}) async {
    final kept = await _call('PUT', '/me/drafts/${draft.id}', body: {'edited_at': editedAt.toIso8601String(), 'content': DraftDto.content(draft)});
    return DraftDto.tryParse(kept as Map<String, dynamic>);
  }

  Future<void> deleteDraft(String id) => _call('DELETE', '/me/drafts/$id');

  // ── discovery ──
  /// Items comparable to [listingId], closest first.
  Future<SimilarPageDto> similar(int listingId, {int limit = 20, int offset = 0, bool sameSize = false}) =>
      _object('GET', '/listings/$listingId/similar', SimilarPageDto.fromJson, query: {
        'limit': ['$limit'],
        'offset': ['$offset'],
        if (sameSize) 'same_size': ['true'],
      });

  /// Picked for me. `feed_changed`: start again without [cursor].
  Future<PicksPageDto> recommendations({int limit = 20, String? cursor, bool refresh = false}) =>
      _object('GET', '/me/recommendations', PicksPageDto.fromJson, query: {
        'limit': ['$limit'],
        'cursor': ?(cursor == null ? null : [cursor]),
        if (refresh) 'refresh': ['true'],
      });

  /// What I saw and searched. Not repeated: twice would count double.
  Future<void> sendActivity({required List<Map<String, Object?>> listings, required List<Map<String, Object?>> searches}) =>
      _call('POST', '/me/activity', body: {'listings': listings, 'searches': searches}, repeatable: false);

  Future<void> sendPickFeedback(int listingId, PickFeedback feedback) =>
      _call('PUT', '/me/recommendations/feedback/$listingId', body: {'kind': feedback.wire});

  Future<void> withdrawPickFeedback(int listingId) => _call('DELETE', '/me/recommendations/feedback/$listingId');

  Future<void> forgetTaste() => _call('DELETE', '/me/recommendations/history');

  // ---- chat ----
  Future<List<ConversationDto>> conversations() => _list('/conversations', ConversationDto.fromJson);

  Future<SnapshotDto> openConversation(int listingId) => _snapshot('POST', '/conversations', body: {'listing_id': listingId});

  Future<SnapshotDto> conversation(int id, {int? afterId, int? beforeId, int? afterRevision}) => _snapshot('GET', '/conversations/$id', query: {
        if (afterId != null) 'after_id': ['$afterId'],
        if (beforeId != null) 'before_id': ['$beforeId'],
        if (afterRevision != null) 'after_revision': ['$afterRevision'],
      });

  /// Pins or flags the conversation, for me only.
  Future<ConversationDto> organise(int id, {bool? pinned, bool? flagged}) =>
      _object('PATCH', '/conversations/$id/state', ConversationDto.fromJson, body: {'pinned': ?pinned, 'flagged': ?flagged});

  /// Removes the conversation from my inbox only.
  Future<void> deleteConversation(int id) => _call('DELETE', '/conversations/$id', repeatable: false);

  Future<SnapshotDto> editMessage(int messageId, String text) => _snapshot('PATCH', '/messages/$messageId', body: {'text': text});

  Future<SnapshotDto> deleteMessage(int messageId, {required bool forEveryone}) => _snapshot('DELETE', '/messages/$messageId', query: {
        'for': [forEveryone ? 'everyone' : 'me'],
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

  Future<SnapshotDto> reserve(int conversationId, {int quantity = 1, int? variantId}) => _snapshot(
        'POST',
        '/conversations/$conversationId/reservation',
        body: quantity == 1 && variantId == null ? null : {'quantity': quantity, 'variant_id': ?variantId},
      );

  /// The seller's answer to a request.
  Future<SnapshotDto> answerReservation(int reservationId, {required bool accept}) =>
      _snapshot('POST', '/reservations/$reservationId/${accept ? 'accept' : 'reject'}');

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

  /// What buyers asked me for. An older backend has no such list: there a
  /// reservation needs no answer.
  Future<List<ReservationDto>> reservationRequests() async {
    try {
      return await _list('/me/reservation-requests', ReservationDto.fromJson);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return const [];
      rethrow;
    }
  }

  Future<List<HandoverDto>> myHandovers() => _list('/me/handovers', HandoverDto.fromJson);

  Future<List<ReportDto>> myReports() => _list('/me/reports', ReportDto.fromJson);

  Future<ReportDto> report({
    required String target,
    required String reason,
    int? listingId,
    int? userId,
    int? conversationId,
    String details = '',
  }) =>
      _object(
        'POST',
        '/me/reports',
        ReportDto.fromJson,
        body: {
          'target': target,
          'reason': reason,
          'listing_id': ?listingId,
          'user_id': ?userId,
          'conversation_id': ?conversationId,
          'details': details,
        },
        repeatable: false,
      );

  // ---- moderation: answered to the moderators only ----
  Future<ModerationOverviewDto> moderationOverview() => _object('GET', '/admin/overview', ModerationOverviewDto.fromJson);

  Future<ModerationPageDto> moderationReports({String? status, String? target, String? reason, String text = '', int? beforeId}) =>
      _object('GET', '/admin/reports', ModerationPageDto.fromJson, query: {
        if (target != null) 'target': [target],
        if (reason != null) 'reason': [reason],
        if (text.isNotEmpty) 'q': [text],
        if (status != null) 'status': [status],
        if (beforeId != null) 'before_id': ['$beforeId'],
      });

  Future<ModerationReportDto> moderationReport(int id) => _object('GET', '/admin/reports/$id', ModerationReportDto.fromJson);

  Future<ModerationReportDto> decide(int reportId, {required String action, String? reason, String note = '', int? days}) => _object(
        'POST',
        '/admin/reports/$reportId/decision',
        ModerationReportDto.fromJson,
        body: {'action': action, 'reason': ?reason, 'note': note, 'days': ?days},
        repeatable: false,
      );

  /// The owner's pages: appeals, and the log of every decision.
  Future<AdminAppealPageDto> appeals({String? status, int? beforeId}) => _object('GET', '/admin/appeals', AdminAppealPageDto.fromJson, query: {
        if (status != null) 'status': [status],
        if (beforeId != null) 'before_id': ['$beforeId'],
      });

  Future<AdminAppealDto> appeal(int id) => _object('GET', '/admin/appeals/$id', AdminAppealDto.fromJson);

  Future<AdminAppealDto> answerAppeal(int id, {required String action, String answer = '', String note = ''}) => _object(
        'POST',
        '/admin/appeals/$id/decision',
        AdminAppealDto.fromJson,
        body: {'action': action, 'answer': answer, 'note': note},
        repeatable: false,
      );

  Future<List<ModerationActionDto>> moderationLog({int? beforeId}) async {
    final page = await _call('GET', '/admin/actions', query: {
      if (beforeId != null) 'before_id': ['$beforeId'],
    });
    return _parse(() => (page as Map<String, dynamic>).list('items', ModerationActionDto.fromJson));
  }

  /// What was decided about me.
  Future<List<NoticeDto>> decisionsAboutMe() => _list('/me/moderation', NoticeDto.fromJson);

  Future<AppealDto> appealDecision(int decisionId, String message) =>
      _object('POST', '/me/moderation/$decisionId/appeal', AppealDto.fromJson, body: {'message': message}, repeatable: false);

  /// For somebody who cannot sign in: the same proof as to sign in.
  Future<AppealDto> appealSuspension({String email = '', String password = '', String? googleIdToken, required String message}) => _object(
        'POST',
        '/auth/appeal',
        AppealDto.fromJson,
        body: {if (googleIdToken == null) ...{'email': email, 'password': password}, 'google_id_token': ?googleIdToken, 'message': message},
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
