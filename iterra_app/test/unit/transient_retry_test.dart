// Retry of the listing endpoints after transient failures, e.g. the first
// request to a sleeping Render free service (it wakes in up to ~1 minute).
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/listing_api_service.dart';
import 'package:iterra/data/remote/transient_retry.dart';

/// The cold-start policy, without real pauses. [pauses] records them.
RetryPolicy fastColdStart(List<Duration> pauses) => RetryPolicy(
      maxAttempts: RetryPolicy.coldStart.maxAttempts,
      timeoutFactors: RetryPolicy.coldStart.timeoutFactors,
      pauses: RetryPolicy.coldStart.pauses,
      sleep: (d) async => pauses.add(d),
    );

http.Response json(Object body, int status) =>
    http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

Map<String, dynamic> stored(Map<String, dynamic> body) =>
    {...body, 'id': 7, 'status': 'active', 'created_at': '2026-12-12T10:00:00Z', 'image_refs': body['image_refs'] ?? []};

NewListing newListing({String? key}) => NewListing(
      title: 'Lamp',
      description: '',
      price: 900,
      categoryId: 'home',
      condition: ItemCondition.good,
      wilayaId: 'alger',
      sellerId: 'me',
      openToOffers: true,
      photoCount: 1,
      imageRefs: key == null ? const [] : const ['https://res.cloudinary.com/demo/image/upload/v1/a.jpg'],
      publishKey: key,
    );

const base = Duration(milliseconds: 20);

void main() {
  group('RetryPolicy.coldStart', () {
    test('waits 10 s, 20 s, then 30 s per attempt, at most about 63 s in all', () {
      const p = RetryPolicy.coldStart;
      const t = Duration(seconds: 10);
      expect([for (var n = 0; n < p.maxAttempts; n++) p.timeoutFor(n, t)],
          const [Duration(seconds: 10), Duration(seconds: 20), Duration(seconds: 30)]);
      final total = p.timeoutFor(0, t) + p.timeoutFor(1, t) + p.timeoutFor(2, t) + p.pauses.fold(Duration.zero, (a, b) => a + b);
      expect(total, const Duration(seconds: 63));
    });

    test('only timeouts, lost connections and HTTP 502/503/504 are transient', () {
      bool t(ApiErrorKind k, [int? code]) => RetryPolicy.isTransient(ApiException(k, '', statusCode: code));
      expect(t(ApiErrorKind.timeout), isTrue);
      expect(t(ApiErrorKind.network), isTrue);
      expect(t(ApiErrorKind.server, 502), isTrue);
      expect(t(ApiErrorKind.server, 503), isTrue);
      expect(t(ApiErrorKind.server, 504), isTrue);
      expect(t(ApiErrorKind.server, 500), isFalse);
      expect(t(ApiErrorKind.invalidRequest, 422), isFalse);
      expect(t(ApiErrorKind.invalidRequest, 429), isFalse);
      expect(t(ApiErrorKind.badResponse), isFalse);
    });
  });

  group('GET /listings', () {
    test('a sleeping server: the first attempts time out, a later one answers', () async {
      var calls = 0;
      final pauses = <Duration>[];
      final api = HttpListingApiService(
        baseUrl: 'http://api.test',
        timeout: base,
        retry: fastColdStart(pauses),
        client: MockClient((_) {
          calls++;
          // Attempts 1 and 2 hang (server waking up); attempt 3 answers.
          if (calls < 3) return Completer<http.Response>().future;
          return Future.value(json({'items': [], 'count': 0, 'total': 0}, 200));
        }),
      );
      expect(await api.fetchListings(), isEmpty);
      expect(calls, 3);
      expect(pauses, const [Duration(seconds: 1), Duration(seconds: 2)]);
    });

    test('still down after every attempt: the normal timeout error, after 3 attempts', () async {
      var calls = 0;
      final api = HttpListingApiService(
        baseUrl: 'http://api.test',
        timeout: base,
        retry: fastColdStart([]),
        client: MockClient((_) {
          calls++;
          return Completer<http.Response>().future;
        }),
      );
      await expectLater(api.fetchListings(), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.timeout)));
      expect(calls, 3);
    });

    test('no network: a network error after 3 quick attempts', () async {
      var calls = 0;
      final api = HttpListingApiService(
        baseUrl: 'http://api.test',
        retry: fastColdStart([]),
        client: MockClient((_) async {
          calls++;
          throw http.ClientException('Connection refused');
        }),
      );
      await expectLater(api.fetchListings(), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.network)));
      expect(calls, 3);
    });

    test('HTTP 503 is retried; HTTP 500 and 4xx are not', () async {
      for (final (status, expectedCalls) in [(503, 3), (500, 1), (422, 1)]) {
        var calls = 0;
        final api = HttpListingApiService(
          baseUrl: 'http://api.test',
          retry: fastColdStart([]),
          client: MockClient((_) async {
            calls++;
            return json({'detail': 'x'}, status);
          }),
        );
        await expectLater(api.fetchListings(), throwsA(isA<ApiException>()));
        expect(calls, expectedCalls, reason: 'HTTP $status');
      }
    });

    test('RetryPolicy.none keeps the old single attempt', () async {
      var calls = 0;
      final api = HttpListingApiService(
        baseUrl: 'http://api.test',
        retry: RetryPolicy.none,
        client: MockClient((_) async {
          calls++;
          throw http.ClientException('Connection refused');
        }),
      );
      await expectLater(api.fetchListings(), throwsA(isA<ApiException>()));
      expect(calls, 1);
    });
  });

  group('POST /listings', () {
    test('with an Idempotency-Key: retried with the same key and the same body', () async {
      final seen = <http.Request>[];
      final api = HttpListingApiService(
        baseUrl: 'http://api.test',
        timeout: base,
        retry: fastColdStart([]),
        client: MockClient((req) {
          seen.add(req);
          // The first answer is lost (timeout); the server, which stored
          // the listing, replays it for the same key.
          if (seen.length == 1) return Completer<http.Response>().future;
          return Future.value(json(stored(jsonDecode(req.body) as Map<String, dynamic>), 201));
        }),
      );
      final dto = await api.createListing(newListing(key: 'pk_abcdef123456'));
      expect(dto.id, 7);
      expect(seen, hasLength(2));
      expect(seen.map((r) => r.headers['idempotency-key']), everyElement('pk_abcdef123456'));
      expect(seen[0].body, seen[1].body);
    });

    test('without an Idempotency-Key: never sent twice', () async {
      var calls = 0;
      final api = HttpListingApiService(
        baseUrl: 'http://api.test',
        timeout: base,
        retry: fastColdStart([]),
        client: MockClient((_) {
          calls++;
          return Completer<http.Response>().future;
        }),
      );
      await expectLater(api.createListing(newListing()), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.timeout)));
      expect(calls, 1);
    });

    test('a refused listing (HTTP 422) is not sent again, even with a key', () async {
      var calls = 0;
      final api = HttpListingApiService(
        baseUrl: 'http://api.test',
        retry: fastColdStart([]),
        client: MockClient((_) async {
          calls++;
          return json({'detail': 'bad'}, 422);
        }),
      );
      await expectLater(api.createListing(newListing(key: 'pk_abcdef123456')), throwsA(isA<ApiException>()));
      expect(calls, 1);
    });
  });
}
