import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../models/new_listing.dart';
import 'api_exception.dart';
import 'listing_dto.dart';
import 'transient_retry.dart';

/// HTTP access to the listing endpoints of the Iterra backend.
/// Every failure comes out as an [ApiException].
abstract interface class ListingApiService {
  /// `GET /listings`, newest first.
  Future<List<ListingDto>> fetchListings();

  /// `POST /listings`. Returns the listing as stored by the server. With a
  /// [NewListing.publishKey], sending the same listing again returns the
  /// one stored the first time.
  Future<ListingDto> createListing(NewListing listing);

  /// Releases the HTTP connection pool.
  void close();
}

class HttpListingApiService implements ListingApiService {
  /// [retry]: how a transient failure (timeout, no connection, HTTP
  /// 502/503/504) is retried; see [RetryPolicy.coldStart]. Only requests
  /// that are safe to repeat are retried.
  HttpListingApiService({String? baseUrl, http.Client? client, Duration? timeout, this._retry = RetryPolicy.coldStart})
      : _baseUrl = ApiConfig.normalize(baseUrl ?? ApiConfig.baseUrl),
        _client = client ?? http.Client(),
        _timeout = timeout ?? ApiConfig.requestTimeout;

  final String _baseUrl;
  final http.Client _client;
  final Duration _timeout;
  final RetryPolicy _retry;

  static const _jsonHeaders = {'content-type': 'application/json', 'accept': 'application/json'};

  Uri get _listingsUri => Uri.parse('$_baseUrl/listings');

  @override
  Future<List<ListingDto>> fetchListings() async {
    // A GET changes nothing: always safe to send again.
    final body = await _retry.run(
      _timeout,
      (_, timeout) => _send(() => _client.get(_listingsUri, headers: const {'accept': 'application/json'}), expect: 200, timeout: timeout),
    );
    return _parse(() {
      final items = (body as Map<String, dynamic>)['items'] as List<dynamic>;
      return [for (final i in items) ListingDto.fromJson(i as Map<String, dynamic>)];
    });
  }

  @override
  Future<ListingDto> createListing(NewListing listing) async {
    Future<Object?> post(Duration timeout) => _send(
          () => _client.post(
            _listingsUri,
            headers: {..._jsonHeaders, 'idempotency-key': ?listing.publishKey},
            body: jsonEncode(ListingDto.createBody(listing)),
          ),
          expect: 201,
          timeout: timeout,
        );
    // Sent again only with an Idempotency-Key: the same key makes the server
    // return the listing stored by an earlier attempt (its answer may have
    // been lost) instead of storing a duplicate. Without a key: one attempt.
    final body = listing.publishKey == null ? await post(_timeout) : await _retry.run(_timeout, (_, timeout) => post(timeout));
    return _parse(() => ListingDto.fromJson(body as Map<String, dynamic>));
  }

  /// Runs the request, maps transport errors and unexpected status codes.
  Future<Object?> _send(Future<http.Response> Function() request, {required int expect, required Duration timeout}) async {
    final http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw ApiException(ApiErrorKind.timeout, 'No answer from $_baseUrl within ${timeout.inSeconds} s');
    } on SocketException catch (e) {
      throw ApiException(ApiErrorKind.network, 'Cannot reach $_baseUrl: ${e.message}');
    } on http.ClientException catch (e) {
      throw ApiException(ApiErrorKind.network, 'Cannot reach $_baseUrl: ${e.message}');
    }
    if (response.statusCode != expect) {
      throw ApiException.fromResponse(response);
    }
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

  @override
  void close() => _client.close();
}
