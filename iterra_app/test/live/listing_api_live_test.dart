// Calls a running Iterra backend through the app's real ListingApiService,
// ListingRepository and ListingCubit (no fakes). Skipped unless an address
// is given:
//
//   cd iterra_backend && uvicorn app.main:app --port 8000
//   flutter test test/live --dart-define=LIVE_API_URL=http://127.0.0.1:8000

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/listing_api_service.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/listings/logic/listing_cubit.dart';

const _url = String.fromEnvironment('LIVE_API_URL');

void main() {
  // flutter_test replaces HttpClient with a stub that answers 400; this test
  // needs the real network.
  setUpAll(() => HttpOverrides.global = null);

  test('publish and read back through the real backend', skip: _url.isEmpty, () async {
    final api = HttpListingApiService(baseUrl: _url);
    final repo = ListingRepository.remote(api: api);
    final cubit = ListingCubit(repo);
    final title = 'Live check ${DateTime.now().millisecondsSinceEpoch}';

    await cubit.load();
    expect(cubit.state, isA<ListingLoaded>());
    final before = cubit.state.listings.length;

    final result = await cubit.publish(NewListing(
      title: title,
      description: 'Sent by test/live/listing_api_live_test.dart',
      price: 3100,
      categoryId: 'leisure',
      condition: ItemCondition.likeNew,
      wilayaId: 'blida',
      sellerId: 'me',
      openToOffers: true,
      photoCount: 2,
    ));
    expect(result, isA<PublishSuccess>());
    final created = (result as PublishSuccess).listing;
    expect(created.id, startsWith('srv'));
    expect(cubit.state, isA<ListingLoaded>());
    expect(cubit.state.listings.length, before + 1);
    expect(cubit.state.listings.first.title.en, title);
    expect(repo.byId(created.id).title.en, title);

    final refused = await cubit.publish(const NewListing(
      title: 'Bad price',
      description: '',
      price: 0,
      categoryId: 'leisure',
      condition: ItemCondition.good,
      wilayaId: 'blida',
      sellerId: 'me',
      openToOffers: true,
      photoCount: 1,
    ));
    expect(refused, isA<PublishFailure>());
    expect((refused as PublishFailure).kind, ApiErrorKind.invalidRequest);

    await cubit.close();
    repo.dispose();
    api.close();
  });

  test('a stopped server is reported as a network error', skip: _url.isEmpty, () async {
    final api = HttpListingApiService(baseUrl: 'http://127.0.0.1:1');
    final cubit = ListingCubit(ListingRepository.remote(api: api));
    await cubit.load();
    expect(cubit.state, isA<ListingFailure>());
    expect((cubit.state as ListingFailure).kind, ApiErrorKind.network);
    await cubit.close();
    api.close();
  });
}
