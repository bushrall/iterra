import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/repositories/activity_repository.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/listings/logic/listing_cubit.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';

import '../fakes/fake_listing_api_service.dart';

/// The sell flow wired as in the app: SellController → ListingCubit.publish.
void main() {
  late FakeListingApiService api;
  late ListingRepository repo;
  late ListingCubit cubit;
  late SellController sell;

  setUp(() {
    api = FakeListingApiService();
    repo = ListingRepository.remote(api: api);
    cubit = ListingCubit(repo);
    sell = SellController(repo, ActivityRepository(), publisher: cubit.publish);
  });

  tearDown(() {
    sell.dispose();
    cubit.close();
    repo.dispose();
  });

  void fillDraft() => sell
    ..startDraft('phones')
    ..setTitle('Pixel 7')
    ..setDescription('Like new, with case')
    ..setPrice('42000')
    ..setField('model', 'Pixel 7')
    ..setField('storage', '128 GB')
    ..setCondition(ItemCondition.likeNew)
    ..toggleOffers();

  test('a finished upload publishes the draft to the backend', () {
    fakeAsync((async) {
      fillDraft();
      sell.publish(online: true);
      async.elapse(const Duration(seconds: 30));
      expect(sell.phase, UploadPhase.done);
      expect(sell.publishError, isNull);

      final sent = api.created.single;
      expect(sent.title, 'Pixel 7');
      expect(sent.price, 42000);
      expect(sent.categoryId, 'phones');
      expect(sent.condition, ItemCondition.likeNew);
      expect(sent.openToOffers, isFalse);
      expect(sent.sellerId, 'me');
      expect(sent.attributes.map((a) => a.label.en), containsAll(['Model', 'Storage']));

      expect(sell.publishedListingId, 'srv1');
      expect(sell.publishedCatalogueNo, 1);
      expect(repo.byId('srv1').title.en, 'Pixel 7');
      expect(cubit.state.listings.map((l) => l.id), ['srv1'], reason: 'the feed was refreshed');
    });
  });

  test('a backend failure shows the failed state, and retry publishes', () {
    fakeAsync((async) {
      fillDraft();
      api.failWith = const ApiException(ApiErrorKind.network, 'Connection refused');
      sell.publish(online: true);
      async.elapse(const Duration(seconds: 30));
      expect(sell.phase, UploadPhase.failed);
      expect(sell.publishError, ApiErrorKind.network);
      expect(sell.publishedListingId, isNull);
      expect(api.created, isEmpty);

      api.failWith = null;
      sell.retry();
      expect(sell.publishError, isNull);
      async.elapse(const Duration(seconds: 5));
      expect(sell.phase, UploadPhase.done);
      expect(api.created.length, 1);
      expect(sell.publishedListingId, 'srv1');
    });
  });

  test('offline publishing waits, then goes to the backend when the network returns', () {
    fakeAsync((async) {
      fillDraft();
      sell.publish(online: false);
      async.elapse(const Duration(seconds: 10));
      expect(sell.phase, UploadPhase.waitingForNetwork);
      expect(api.created, isEmpty);
      sell.resume();
      async.elapse(const Duration(seconds: 30));
      expect(sell.phase, UploadPhase.done);
      expect(api.created.length, 1);
    });
  });
}
