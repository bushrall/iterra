import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/listing_dto.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/listings/logic/listing_cubit.dart';

import '../fakes/fake_listing_api_service.dart';

const lamp = NewListing(
  title: 'Desk lamp',
  description: 'Brass, works.',
  price: 2500,
  categoryId: 'home',
  condition: ItemCondition.good,
  wilayaId: 'alger',
  sellerId: 'me',
  openToOffers: false,
  photoCount: 2,
);

const offline = ApiException(ApiErrorKind.network, 'Connection refused');

void main() {
  late FakeListingApiService api;
  late ListingRepository repo;
  late ListingCubit cubit;

  setUp(() {
    api = FakeListingApiService();
    repo = ListingRepository.remote(api: api);
    cubit = ListingCubit(repo);
  });

  tearDown(() async {
    await cubit.close();
    repo.dispose();
  });

  group('ListingRepository (remote)', () {
    test('fetchListings merges backend listings into the shared catalogue', () async {
      final mockCount = repo.all.length;
      await api.createListing(lamp);
      final fetched = await repo.fetchListings();
      expect(fetched.single.id, ListingDto.appId(1));
      expect(repo.all.length, mockCount + 1);
      expect(repo.all.first.id, 'srv1', reason: 'newest first in the catalogue');
      expect(repo.maybeById('srv1')?.title.en, 'Desk lamp', reason: 'product details find it by id');
      expect(repo.bySeller('me').any((l) => l.id == 'srv1'), isTrue, reason: 'it shows on the seller dashboard');

      await repo.fetchListings();
      expect(repo.all.length, mockCount + 1, reason: 'a reload replaces, never duplicates');
    });

    test('publishListing stores through the API and adds the stored listing', () async {
      var notified = 0;
      repo.addListener(() => notified++);
      final created = await repo.publishListing(lamp);
      expect(api.created.single.title, 'Desk lamp');
      expect(created.id, 'srv1');
      expect(created.openToOffers, isFalse);
      expect(repo.remoteListings.map((l) => l.id), ['srv1']);
      expect(notified, 1);
    });

    test('backend errors reach the caller as ApiException and leave the catalogue alone', () async {
      final before = repo.all.length;
      api.failWith = offline;
      await expectLater(repo.fetchListings(), throwsA(isA<ApiException>()));
      await expectLater(repo.publishListing(lamp), throwsA(isA<ApiException>()));
      expect(repo.all.length, before);
    });

    test('the offline repository has no backend', () {
      final local = ListingRepository();
      expect(local.isRemote, isFalse);
      expect(local.fetchListings, throwsStateError);
      local.dispose();
    });
  });

  group('ListingCubit', () {
    test('starts in ListingInitial', () {
      expect(cubit.state, isA<ListingInitial>());
    });

    test('load emits loading, then loaded with the listings', () async {
      await api.createListing(lamp);
      final states = <ListingState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.load();
      await Future<void>.delayed(Duration.zero); // let the stream deliver
      await sub.cancel();
      expect(states, [isA<ListingLoading>(), isA<ListingLoaded>()]);
      expect(cubit.state.listings.single.title.en, 'Desk lamp');
    });

    test('an empty backend gives ListingLoaded with no listings', () async {
      await cubit.load();
      expect(cubit.state, isA<ListingLoaded>());
      expect(cubit.state.listings, isEmpty);
    });

    test('a failed request emits ListingFailure with its kind', () async {
      api.failWith = offline;
      final states = <ListingState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.load();
      await Future<void>.delayed(Duration.zero); // let the stream deliver
      await sub.cancel();
      expect(states, [isA<ListingLoading>(), isA<ListingFailure>()]);
      expect((cubit.state as ListingFailure).kind, ApiErrorKind.network);
    });

    test('a failed reload keeps the listings already shown', () async {
      await api.createListing(lamp);
      await cubit.load();
      api.failWith = const ApiException(ApiErrorKind.server, 'HTTP 503');
      await cubit.load();
      expect(cubit.state, isA<ListingFailure>());
      expect(cubit.state.listings.single.title.en, 'Desk lamp');
    });

    test('publish stores the listing and refreshes the feed', () async {
      await cubit.load();
      final fetchesBefore = api.fetchCalls;
      final result = await cubit.publish(lamp);
      expect(result, isA<PublishSuccess>());
      expect((result as PublishSuccess).listing.title.en, 'Desk lamp');
      expect(api.fetchCalls, fetchesBefore + 1, reason: 'the feed reloads after publishing');
      expect(cubit.state, isA<ListingLoaded>());
      expect(cubit.state.listings.map((l) => l.id), ['srv1']);
    });

    test('publish returns a failure and leaves the feed unchanged when the backend refuses', () async {
      await cubit.load();
      api.failWith = const ApiException(ApiErrorKind.invalidRequest, 'HTTP 422');
      final result = await cubit.publish(lamp);
      expect(result, isA<PublishFailure>());
      expect((result as PublishFailure).kind, ApiErrorKind.invalidRequest);
      expect(cubit.state, isA<ListingLoaded>());
      expect(cubit.state.listings, isEmpty);
    });

    test('nothing is emitted after close', () async {
      final pending = cubit.load();
      await cubit.close();
      await pending;
      expect(cubit.isClosed, isTrue);
    });
  });
}
