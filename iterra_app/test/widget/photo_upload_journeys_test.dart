import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/photos/photo_issue.dart';
import 'package:iterra/data/photos/photo_picker.dart';
import 'package:iterra/data/reference/category_catalog.dart';
import 'package:iterra/data/repositories/reference_repository.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:iterra/features/sell/presentation/screens/published_screen.dart';
import 'package:iterra/features/sell/presentation/screens/sell_form_screen.dart';
import 'package:iterra/features/sell/presentation/screens/upload_screen.dart';
import 'package:iterra/features/sell/presentation/widgets/photo_strip.dart';
import 'package:iterra/shared/widgets/indicators/item_plate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../fakes/fake_listing_api_service.dart';
import '../fakes/fake_photo_services.dart';
import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

/// The sell form with real photos, through the real screens. The gallery,
/// the photo storage and the upload endpoint are fakes.
void main() {
  Finder addSlot() => find.descendant(of: find.byType(PhotoStrip), matching: find.text(en.addPhoto));

  Future<SellController> openForm(WidgetTester tester, FakePhotos photos, FakeListingApiService api) async {
    await pumpIterra(tester, location: Routes.sell, listingApi: api, photos: photos.services);
    await tapText(tester, const ReferenceRepository().categories.first.label.en);
    expect(find.byType(SellFormScreen), findsOneWidget);
    return tester.element(find.byType(SellFormScreen)).read<SellController>();
  }

  Future<void> fill(WidgetTester tester) async {
    await tapText(tester, CategoryCatalog.of('clothing').subcategories.first.label.en); // required for a new listing
    final fields = find.byType(EditableText);
    await tester.enterText(fields.first, 'Camel wool coat');
    await tester.enterText(fields.last, '4800');
    await settle(tester);
  }

  Future<void> tapAdd(WidgetTester tester) async {
    await tester.tap(addSlot());
    await settle(tester);
  }

  int photoSlots(WidgetTester tester) =>
      tester.widgetList<ItemPlate>(find.descendant(of: find.byType(PhotoStrip), matching: find.byType(ItemPlate))).length;

  testWidgets('Add opens the gallery; chosen photos fill the slots; remove and cancel work', (tester) async {
    final photos = FakePhotos();
    final sell = await openForm(tester, photos, FakeListingApiService());
    expect(photoSlots(tester), 0, reason: 'a new listing starts without a placeholder photo');

    photos.picker.willReturn([photos.galleryPhoto('a.jpg', seed: 1), photos.galleryPhoto('b.jpg', seed: 2)]);
    await tapAdd(tester);
    expect(photoSlots(tester), 2);
    expect(find.text(en.cover), findsOneWidget);
    final plates = tester.widgetList<ItemPlate>(find.descendant(of: find.byType(PhotoStrip), matching: find.byType(ItemPlate)));
    expect(plates.every((p) => p.image != null), isTrue, reason: 'the chosen photos are drawn in the slots');

    // Cancel: nothing changes, no message.
    photos.picker.willReturn([]);
    await tapAdd(tester);
    expect(photoSlots(tester), 2);
    expect(find.text(en.photoIssue(PhotoIssue.unsupportedType)), findsNothing);

    // The first slot's remove button.
    await tester.tap(find.descendant(of: find.byType(PhotoStrip), matching: find.byType(GestureDetector)).first);
    await settle(tester);
    expect(photoSlots(tester), 1);
    expect(sell.draft!.photos.single.localPath, photos.files.stored.keys.last);
    await unmount(tester);
  });

  testWidgets('a file that is not a photo is refused with a message', (tester) async {
    final photos = FakePhotos();
    await openForm(tester, photos, FakeListingApiService());
    photos.picker.willReturn([photos.galleryPhoto('doc.jpg', bytes: [0x25, 0x50, 0x44, 0x46, 1, 2, 3, 4])]);
    await tapAdd(tester);
    expect(photoSlots(tester), 0);
    expect(find.text(en.photoIssue(PhotoIssue.unsupportedType)), findsOneWidget);
    await settle(tester, const Duration(seconds: 5));
    await unmount(tester);
  });

  testWidgets('publish: photos are uploaded, then the listing goes live with their URLs', (tester) async {
    final photos = FakePhotos();
    final api = FakeListingApiService();
    await openForm(tester, photos, api);
    photos.picker.willReturn([photos.galleryPhoto('a.jpg', seed: 1), photos.galleryPhoto('b.jpg', seed: 2)]);
    await tapAdd(tester);
    await fill(tester);
    photos.uploader.delay = const Duration(seconds: 1);
    await tapText(tester, en.publish);
    expect(find.byType(UploadScreen), findsOneWidget);
    expect(find.text(en.uploaded), findsOneWidget, reason: 'photo 1 done, photo 2 still sending');
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(PublishedScreen), findsOneWidget);
    expect(photos.uploader.uploadedIds, hasLength(2));
    final sent = api.created.single;
    expect(sent.title, 'Camel wool coat');
    expect(sent.imageRefs, [for (final id in photos.uploader.uploadedIds) FakeImageUploadApi.urlFor(id)]);
    expect(sent.photoCount, 2);
    await unmount(tester);
  });

  testWidgets('an upload failure keeps the draft; Retry now finishes without duplicates', (tester) async {
    final photos = FakePhotos();
    final api = FakeListingApiService();
    await openForm(tester, photos, api);
    photos.picker.willReturn([photos.galleryPhoto('a.jpg', seed: 1), photos.galleryPhoto('b.jpg', seed: 2)]);
    await tapAdd(tester);
    await fill(tester);
    photos.uploader.failAtCall = 2;
    await tapText(tester, en.publish);
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(UploadScreen), findsOneWidget);
    expect(find.text(en.photoUploadFailedBody), findsOneWidget);
    expect(find.text(en.uploaded), findsOneWidget, reason: 'photo 1 is uploaded');
    expect(api.created, isEmpty);

    await tapText(tester, en.retryNow);
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(PublishedScreen), findsOneWidget);
    expect(photos.uploader.uploadedIds, hasLength(2), reason: 'photo 1 was not uploaded again');
    expect(api.stored, hasLength(1));
    await unmount(tester);
  });

  testWidgets('offline: the listing waits as a draft with its photos, and goes out when online', (tester) async {
    final photos = FakePhotos();
    final api = FakeListingApiService();
    final sell = await openForm(tester, photos, api);
    photos.picker.willReturn([photos.galleryPhoto('a.jpg', seed: 1)]);
    await tapAdd(tester);
    await fill(tester);
    sell.publish(online: false);
    await settle(tester);
    expect(sell.phase, UploadPhase.waitingForNetwork);
    expect(sell.savedDrafts.first.photos, hasLength(1));
    expect(photos.uploader.calls, 0);
    sell.resume();
    await settle(tester, const Duration(seconds: 3));
    expect(sell.phase, UploadPhase.done);
    expect(api.created.single.imageRefs, hasLength(1));
    await unmount(tester);
  });

  testWidgets('a photo no longer on the phone is marked Missing and blocks Publish', (tester) async {
    final photos = FakePhotos();
    final api = FakeListingApiService();
    final sell = await openForm(tester, photos, api);
    photos.picker.willReturn([photos.galleryPhoto('a.jpg', seed: 1), photos.galleryPhoto('b.jpg', seed: 2)]);
    await tapAdd(tester);
    await fill(tester);
    photos.files.stored.remove(sell.draft!.photos.last.localPath);
    await sell.checkPhotoFiles();
    await settle(tester);
    expect(find.text(en.photoMissing), findsOneWidget);

    await tapText(tester, en.publish);
    expect(find.byType(SellFormScreen), findsOneWidget);
    expect(find.text(en.photosMissing), findsOneWidget);
    expect(photos.uploader.calls, 0);
    await settle(tester, const Duration(seconds: 5));
    await unmount(tester);
  });

  testWidgets('a published listing shows its uploaded photo instead of the artwork', (tester) async {
    final api = FakeListingApiService();
    await api.createListing(NewListing(
      title: 'Brass desk lamp', description: '', price: 2500, categoryId: 'home', condition: ItemCondition.good,
      wilayaId: 'alger', sellerId: 'me', openToOffers: true, photoCount: 1, imageRefs: [FakeImageUploadApi.urlFor('ph_lamp0001')],
    ));
    await pumpIterra(tester, location: Routes.home, listingApi: api);
    final withPhoto = tester.widgetList<ItemPlate>(find.byType(ItemPlate, skipOffstage: false)).where((p) => p.image != null).toList();
    expect(withPhoto, isNotEmpty);
    expect((withPhoto.first.image! as NetworkImage).url, 'https://res.cloudinary.com/demo/image/upload/f_auto,q_auto,c_limit,w_1080/v1/iterra/listings/ph_lamp0001.jpg');
    // Mock listings keep their artwork.
    expect(tester.widgetList<ItemPlate>(find.byType(ItemPlate, skipOffstage: false)).where((p) => p.image == null), isNotEmpty);
    await unmount(tester);
  });

  group('the device picker (image_picker on its platform channel)', () {
    const channel = MethodChannel('plugins.flutter.io/image_picker');
    late List<MethodCall> calls;

    void answer(Object? Function(MethodCall call) handler) {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return handler(call);
      });
    }

    tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    testWidgets('asks for compressed photos within the limit; cancel gives none', (tester) async {
      answer((_) => ['/cache/a.jpg', '/cache/b.jpg']);
      final picker = DevicePhotoPicker(ImagePicker());
      expect(await picker.pick(limit: 3), ['/cache/a.jpg', '/cache/b.jpg']);
      final args = calls.single.arguments as Map;
      expect(args['limit'], 3);
      expect(args['maxWidth'], 1600);
      expect(args['imageQuality'], 82);

      answer((_) => null);
      expect(await picker.pick(limit: 3), isEmpty);
    });

    testWidgets('a refused access is reported as permission denied', (tester) async {
      answer((_) => throw PlatformException(code: 'photo_access_denied', message: 'The user did not allow photo access.'));
      await expectLater(DevicePhotoPicker(ImagePicker()).pick(limit: 2),
          throwsA(isA<PhotoException>().having((e) => e.issue, 'issue', PhotoIssue.permissionDenied)));
      answer((_) => throw PlatformException(code: 'already_active'));
      await expectLater(DevicePhotoPicker(ImagePicker()).pick(limit: 2), throwsA(isA<PhotoException>().having((e) => e.issue, 'issue', PhotoIssue.pickFailed)));
    });
  });
}
