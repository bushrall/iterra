// Uploads a real photo through a running Iterra backend (and so to the
// Cloudinary account configured in iterra_backend/.env), then publishes a
// listing with the returned URL. Skipped unless an address is given:
//
//   cd iterra_backend && uvicorn app.main:app --port 8000
//   flutter test test/live --dart-define=LIVE_API_URL=http://127.0.0.1:8000
//
// With real credentials this stores one small image in the account's
// `iterra/listings` folder (delete it in the Media Library afterwards).

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/image_upload_api.dart';
import 'package:iterra/data/remote/listing_api_service.dart';

const _url = String.fromEnvironment('LIVE_API_URL');

/// Only with the local fake Cloudinary (iterra_backend/tests/fake_cloudinary.py),
/// which can be told to lose an answer; real Cloudinary cannot. Empty: skipped.
const _fakeCloudinary = String.fromEnvironment('FAKE_CLOUDINARY_URL');

/// A valid 1×1 PNG.
const _png = [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, //
  0x00, 0x00, 0x00, 0x01, 0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53, 0xDE, 0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41,
  0x54, 0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00, 0x00, 0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D, 0xB0, 0x00, 0x00, 0x00,
  0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

void main() {
  setUpAll(() => HttpOverrides.global = null);

  test('upload a photo, publish with its URL, retry without duplicates', skip: _url.isEmpty, () async {
    final dir = Directory.systemTemp.createTempSync('iterra_live');
    addTearDown(() => dir.deleteSync(recursive: true));
    final id = 'ph_live${Random().nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}';
    final photo = File('${dir.path}/$id.png')..writeAsBytesSync(_png);
    final uploads = HttpImageUploadApi(baseUrl: _url);
    final listings = HttpListingApiService(baseUrl: _url);
    addTearDown(uploads.close);
    addTearDown(listings.close);

    final first = await uploads.upload(photo.path, photoId: id);
    expect(first.secureUrl, startsWith('https://res.cloudinary.com/'));
    // The same photo id again (a retry): the same image comes back.
    final again = await uploads.upload(photo.path, photoId: id);
    expect(again.secureUrl, first.secureUrl);

    final key = 'pk_live_${DateTime.now().microsecondsSinceEpoch}';
    final listing = NewListing(
      title: 'Live photo check', description: 'test/live/image_upload_live_test.dart', price: 1500, categoryId: 'home',
      condition: ItemCondition.good, wilayaId: 'alger', sellerId: 'me', openToOffers: true, photoCount: 1,
      imageRefs: [first.secureUrl], publishKey: key,
    );
    final created = await listings.createListing(listing);
    final retried = await listings.createListing(listing);
    expect(retried.id, created.id);
    expect(created.imageRefs, [first.secureUrl]);

    // Not an image: refused by the backend before Cloudinary.
    final text = File('${dir.path}/notes.jpg')..writeAsStringSync('not a photo');
    await expectLater(uploads.upload(text.path, photoId: '${id}x'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 415)));
  });

  test('answer lost after Cloudinary stored the photo: the retry gets the original URL and publishes',
      skip: _url.isEmpty || _fakeCloudinary.isEmpty, () async {
    final dir = Directory.systemTemp.createTempSync('iterra_live_dup');
    addTearDown(() => dir.deleteSync(recursive: true));
    final id = 'ph_lost${Random().nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}';
    final photo = File('${dir.path}/$id.png')..writeAsBytesSync(_png);
    final uploads = HttpImageUploadApi(baseUrl: _url);
    final listings = HttpListingApiService(baseUrl: _url);
    addTearDown(uploads.close);
    addTearDown(listings.close);

    Future<Map<String, dynamic>> control(Map<String, Object> cmd) async {
      final client = HttpClient();
      try {
        final req = await client.postUrl(Uri.parse('$_fakeCloudinary/__control'));
        final body = utf8.encode(jsonEncode(cmd));
        req.headers.contentType = ContentType.json;
        req.contentLength = body.length;
        req.add(body);
        final res = await req.close();
        return jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>;
      } finally {
        client.close();
      }
    }

    // Cloudinary stores the photo, but its answer never reaches the backend.
    await control({'lose_next_upload_answer': true});
    await expectLater(uploads.upload(photo.path, photoId: id),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 502)));
    final assets = (await control({}))['assets'] as List;
    expect(assets.where((a) => (a as String).endsWith('/$id')), hasLength(1), reason: 'the photo is stored on Cloudinary');

    // The app retries with the same photo id: Cloudinary answers "existing",
    // the backend reads the stored asset and returns its URL.
    final again = await uploads.upload(photo.path, photoId: id);
    expect(again.secureUrl, startsWith('https://res.cloudinary.com/'));
    expect(again.secureUrl, endsWith('/$id.png'));
    expect((await control({}))['assets'], assets, reason: 'nothing new stored, nothing overwritten');

    final listing = NewListing(
      title: 'Live lost-answer check', description: 'test/live/image_upload_live_test.dart', price: 1500, categoryId: 'home',
      condition: ItemCondition.good, wilayaId: 'alger', sellerId: 'me', openToOffers: true, photoCount: 1,
      imageRefs: [again.secureUrl], publishKey: 'pk_live_lost_${DateTime.now().microsecondsSinceEpoch}',
    );
    final created = await listings.createListing(listing);
    expect(created.imageRefs, [again.secureUrl]);
  });
}
