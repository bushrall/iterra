import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iterra/core/config/api_config.dart';
import 'package:iterra/core/l10n/localized_text.dart';
import 'package:iterra/data/models/listing.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/listing_api_service.dart';

/// A listing exactly as the FastAPI backend returns it.
Map<String, dynamic> serverListing({int id = 1, String title = 'Wool coat'}) => {
      'id': id,
      'title': title,
      'description': 'Worn two winters.',
      'price': 4800,
      'category_id': 'clothing',
      'condition': 'very_good',
      'wilaya_id': 'alger',
      'seller_id': 'me',
      'open_to_offers': false,
      'status': 'active',
      'photo_count': 3,
      'image_refs': <String>[],
      'attributes': [
        {
          'label': {'en': 'Size', 'fr': 'Taille', 'ar': 'المقاس'},
          'value': {'en': 'M', 'fr': 'M', 'ar': 'M'},
        },
      ],
      'created_at': '2026-12-07T10:00:00Z',
    };

const newListing = NewListing(
  title: 'Desk lamp',
  description: '',
  price: 2500,
  categoryId: 'home',
  condition: ItemCondition.likeNew,
  wilayaId: 'oran',
  sellerId: 'me',
  openToOffers: true,
  photoCount: 2,
  attributes: [ListingAttribute(LocalizedText('Material', 'Matière', 'الخامة'), LocalizedText.all('Oak'))],
);

http.Response json(Object body, int status) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

HttpListingApiService service(MockClientHandler handler, {Duration timeout = const Duration(seconds: 1)}) =>
    HttpListingApiService(baseUrl: 'http://api.test/', client: MockClient(handler), timeout: timeout);

Future<ApiException> failure(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e;
  }
  fail('expected an ApiException');
}

void main() {
  group('GET /listings', () {
    test('parses the items and maps them to the app model', () async {
      late http.Request seen;
      final api = service((r) async {
        seen = r;
        return json({'items': [serverListing()], 'count': 1, 'total': 1}, 200);
      });
      final dtos = await api.fetchListings();
      expect(seen.method, 'GET');
      expect(seen.url.toString(), 'http://api.test/listings');

      final l = dtos.single.toListing(now: DateTime.utc(2026, 12, 9, 12));
      expect(l.id, 'srv1');
      expect(l.catalogueNo, 1);
      expect(l.title.en, 'Wool coat');
      expect(l.condition, ItemCondition.veryGood);
      expect(l.status, ListingStatus.active);
      expect(l.openToOffers, isFalse);
      expect(l.photoCount, 3);
      expect(l.postedDaysAgo, 2);
      expect(l.publishedAt, DateTime.utc(2026, 12, 7, 10));
      expect(l.attributes.single.label.fr, 'Taille');
      expect(l.subtitle.en, 'M', reason: 'the subtitle lists the category details');
    });

    test('an empty database gives an empty list', () async {
      final api = service((_) async => json({'items': [], 'count': 0, 'total': 0}, 200));
      expect(await api.fetchListings(), isEmpty);
    });

    test('HTTP 503 is a server error', () async {
      final api = service((_) async => json({'detail': 'The database is unavailable.'}, 503));
      final e = await failure(api.fetchListings());
      expect(e.kind, ApiErrorKind.server);
      expect(e.statusCode, 503);
    });

    test('a body that is not the expected JSON is a bad response', () async {
      expect((await failure(service((_) async => http.Response('<html>', 200)).fetchListings())).kind, ApiErrorKind.badResponse);
      expect((await failure(service((_) async => json({'items': [{'id': 'x'}]}, 200)).fetchListings())).kind, ApiErrorKind.badResponse);
      final unknownCondition = {...serverListing(), 'condition': 'broken'};
      expect((await failure(service((_) async => json({'items': [unknownCondition]}, 200)).fetchListings())).kind, ApiErrorKind.badResponse);
    });

    test('no connection is a network error', () async {
      final api = service((_) async => throw http.ClientException('Connection refused'));
      expect((await failure(api.fetchListings())).kind, ApiErrorKind.network);
    });

    test('no answer in time is a timeout', () async {
      final api = service((_) => Completer<http.Response>().future, timeout: const Duration(milliseconds: 20));
      expect((await failure(api.fetchListings())).kind, ApiErrorKind.timeout);
    });
  });

  group('POST /listings', () {
    test('sends the validated body and returns the stored listing', () async {
      late http.Request seen;
      final api = service((r) async {
        seen = r;
        return json(serverListing(id: 7, title: 'Desk lamp'), 201);
      });
      final created = await api.createListing(newListing);
      expect(seen.method, 'POST');
      expect(seen.headers['content-type'], startsWith('application/json'));
      expect(jsonDecode(seen.body), {
        'title': 'Desk lamp',
        'description': '',
        'price': 2500,
        'category_id': 'home',
        'condition': 'like_new',
        'wilaya_id': 'oran',
        'seller_id': 'me',
        'open_to_offers': true,
        'photo_count': 2,
        'attributes': [
          {
            'label': {'en': 'Material', 'fr': 'Matière', 'ar': 'الخامة'},
            'value': {'en': 'Oak', 'fr': 'Oak', 'ar': 'Oak'},
          },
        ],
      });
      expect(created.id, 7);
    });

    test('HTTP 422 is an invalid request', () async {
      final api = service((_) async => json({'detail': [{'loc': ['body', 'price'], 'msg': 'Input should be greater than 0'}]}, 422));
      final e = await failure(api.createListing(newListing));
      expect(e.kind, ApiErrorKind.invalidRequest);
      expect(e.message, contains('greater than 0'));
    });
  });

  test('the base URL defaults to the Android emulator host and drops trailing slashes', () {
    expect(ApiConfig.baseUrl, ApiConfig.emulatorBaseUrl);
    expect(ApiConfig.normalize(' http://192.168.1.20:8000// '), 'http://192.168.1.20:8000');
  });
}
