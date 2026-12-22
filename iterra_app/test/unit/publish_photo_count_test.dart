import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/remote/listing_dto.dart';
import 'package:iterra/data/repositories/activity_repository.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/listings/logic/listing_cubit.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';

import '../fakes/fake_listing_api_service.dart';

/// Why a listing published "without choosing a photo" arrives with
/// `photo_count: 1` and `image_refs: []`: the sell form opens with one cover
/// photo already in (photos are simulated in Sprint 1, there is no picker),
/// and photos are never uploaded, so the app sends their number only.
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

  Map<String, dynamic> publishAndCaptureBody() {
    late Map<String, dynamic> body;
    fakeAsync((async) {
      sell.publish(online: true);
      async.elapse(const Duration(seconds: 30));
      body = ListingDto.createBody(api.created.single);
    });
    return body;
  }

  test('a new draft already holds the cover photo, so photo_count is 1', () {
    sell
      ..startDraft('home')
      ..setTitle('Oak shelf')
      ..setPrice('3000');
    expect(sell.draft!.photos, hasLength(1));
    final body = publishAndCaptureBody();
    expect(body['photo_count'], 1);
    expect(body.containsKey('image_refs'), isFalse, reason: 'no photo is uploaded; the backend stores its default []');
  });

  test('photo_count follows the photos in the form', () {
    fakeAsync((async) {
      sell
        ..startDraft('home')
        ..setTitle('Oak shelf')
        ..setPrice('3000')
        ..addPhoto()
        ..addPhoto();
      async.elapse(const Duration(seconds: 2));
      sell.removePhoto(0);
    });
    expect(sell.draft!.photos, hasLength(2));
    expect(publishAndCaptureBody()['photo_count'], 2);
  });
}
