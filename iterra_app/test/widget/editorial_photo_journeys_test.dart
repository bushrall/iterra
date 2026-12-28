import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/local/app_database.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/reference/category_catalog.dart';
import 'package:iterra/data/remote/listing_dto.dart';
import 'package:iterra/editorial/screens/product/ed_gallery_screen.dart';
import 'package:iterra/editorial/screens/product/ed_product_screen.dart';
import 'package:iterra/editorial/screens/profile/ed_me_screen.dart';
import 'package:iterra/editorial/screens/sell/ed_sell_category_screen.dart';
import 'package:iterra/editorial/screens/sell/ed_sell_form_screen.dart';
import 'package:iterra/editorial/widgets/ed_buttons.dart';
import 'package:iterra/editorial/widgets/ed_photo.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:iterra/editorial/screens/sell/ed_publish_screens.dart';
import 'package:iterra/features/sell/presentation/widgets/photo_strip.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:iterra/shared/widgets/indicators/item_plate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../fakes/fake_listing_api_service.dart';
import '../fakes/fake_photo_services.dart';
import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

AppSettingsController editorial() => AppSettingsController(design: AppDesign.editorial);

/// The editorial screens on the real photo pipeline (gallery → phone copy →
/// Cloudinary upload through the backend → listing with image URLs) and the
/// SQLite drafts. Gallery, storage, upload and backend are fakes.
void main() {
  Future<SellController> openForm(WidgetTester tester, FakePhotos photos, FakeListingApiService api, {AppDatabase? database}) async {
    await pumpIterra(tester, location: Routes.sell, settings: editorial(), listingApi: api, photos: photos.services, database: database);
    // As a tap on a category band does (EdSellCategoryScreen).
    final sell = tester.element(find.byType(EdSellCategoryScreen)).read<SellController>()..startDraft('clothing');
    tester.element(find.byType(EdSellCategoryScreen)).push(Routes.sellForm);
    await settle(tester);
    expect(find.byType(EdSellFormScreen), findsOneWidget);
    return sell;
  }

  Future<void> addPhotos(WidgetTester tester, FakePhotos photos, int count) async {
    photos.picker.willReturn([for (var i = 0; i < count; i++) photos.galleryPhoto('p$i.jpg', seed: i + 1)]);
    await tester.tap(find.descendant(of: find.byType(PhotoStrip), matching: find.text(en.addPhoto)));
    await settle(tester);
  }

  Future<void> fill(WidgetTester tester) async {
    await tapText(tester, CategoryCatalog.of('clothing').subcategories.first.label.en); // required for a new listing
    final fields = find.byType(EditableText);
    await tester.enterText(fields.first, 'Camel wool coat');
    await tester.enterText(fields.last, '4800');
    await settle(tester);
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    final f = find.byWidgetPredicate((w) => w is EdButton && w.label == label);
    await tester.ensureVisible(f.last);
    await tester.tap(f.last);
    await settle(tester);
  }

  testWidgets('editorial sell form: real photos are uploaded and the listing is published with their URLs', (tester) async {
    final photos = FakePhotos();
    final api = FakeListingApiService();
    await openForm(tester, photos, api);
    await addPhotos(tester, photos, 2);
    final slots = tester.widgetList<ItemPlate>(find.descendant(of: find.byType(PhotoStrip), matching: find.byType(ItemPlate)));
    expect(slots.where((p) => p.image != null), hasLength(2), reason: 'chosen photos are drawn in their slots');
    await fill(tester);
    await tapButton(tester, en.publish);
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(EdUploadScreen).evaluate().isNotEmpty || find.byType(EdPublishedScreen).evaluate().isNotEmpty, isTrue);
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(EdPublishedScreen), findsOneWidget);
    final sent = api.created.single;
    expect(sent.title, 'Camel wool coat');
    expect(sent.imageRefs, [for (final id in photos.uploader.uploadedIds) FakeImageUploadApi.urlFor(id)]);
    expect(sent.imageRefs, hasLength(2));
    await unmount(tester);
  });

  testWidgets('editorial sell form: a photo no longer on the phone blocks Publish', (tester) async {
    final photos = FakePhotos();
    final api = FakeListingApiService();
    final sell = await openForm(tester, photos, api);
    await addPhotos(tester, photos, 2);
    await fill(tester);
    photos.files.stored.remove(sell.draft!.photos.last.localPath);
    await sell.checkPhotoFiles();
    await settle(tester);
    await tapButton(tester, en.publish);
    expect(find.byType(EdSellFormScreen), findsOneWidget);
    expect(find.text(en.photosMissing), findsOneWidget);
    expect(photos.uploader.calls, 0);
    expect(api.created, isEmpty);
    await settle(tester, const Duration(seconds: 5));
    await unmount(tester);
  });

  testWidgets('editorial: a draft with photos is saved to SQLite and reopens from Me → Drafts with its photos', (tester) async {
    final photos = FakePhotos();
    final api = FakeListingApiService();
    // One database for both launches: the draft must survive a restart.
    final database = testDatabase();
    final sell = await openForm(tester, photos, api, database: database);
    final before = sell.savedDrafts.length;
    await addPhotos(tester, photos, 2);
    await fill(tester);
    await tapButton(tester, en.saveDraft);
    await settle(tester);
    expect(sell.savedDrafts.length, before + 1);
    final saved = sell.savedDrafts.firstWhere((d) => en.of(d.title) == 'Camel wool coat');
    expect(saved.photos, hasLength(2), reason: 'photo paths are stored with the draft');
    await sell.flushDraftWrites();
    await unmount(tester);

    // Reopen through the editorial Me screen.
    await pumpIterra(tester, location: '${Routes.me}?tab=drafts', settings: editorial(), listingApi: api, photos: photos.services, database: database);
    expect(find.byType(EdMeScreen), findsOneWidget);
    await tester.tap(find.text('Camel wool coat').first);
    await settle(tester);
    expect(find.byType(EdSellFormScreen), findsOneWidget);
    final reopened = tester.element(find.byType(EdSellFormScreen)).read<SellController>().draft!;
    expect(reopened.title, 'Camel wool coat');
    expect(reopened.photos, hasLength(2));
    expect(reopened.photos.every((p) => p.isReal), isTrue);
    await unmount(tester);
  });

  testWidgets('editorial product page and gallery show the Cloudinary photos of a backend listing', (tester) async {
    final api = FakeListingApiService();
    final created = await api.createListing(NewListing(
      title: 'Brass desk lamp', description: '', price: 2500, categoryId: 'home', condition: ItemCondition.good,
      wilayaId: 'alger', sellerId: 'me', openToOffers: true, photoCount: 2,
      imageRefs: [FakeImageUploadApi.urlFor('ph_lamp0001'), FakeImageUploadApi.urlFor('ph_lamp0002')],
    ));
    // Home first, so the listing cubit loads the backend listing.
    await pumpIterra(tester, location: Routes.home, settings: editorial(), listingApi: api);
    final id = ListingDto.appId(created.id);
    tester.element(find.byType(Navigator).first).push(Routes.product(id));
    await settle(tester);
    expect(find.byType(EdProductScreen), findsOneWidget);
    final cover = tester.widgetList<Image>(find.descendant(of: find.byType(EdPhoto), matching: find.byType(Image))).first;
    final provider = (cover.image as ResizeImage).imageProvider as NetworkImage;
    expect(provider.url, 'https://res.cloudinary.com/demo/image/upload/f_auto,q_auto,c_limit,w_1080/v1/iterra/listings/ph_lamp0001.jpg');
    expect(find.text('1 / 2'), findsOneWidget, reason: 'the pager counts the uploaded photos');

    tester.element(find.byType(EdProductScreen)).push(Routes.gallery(id));
    await settle(tester);
    expect(find.byType(EdGalleryScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('editorial: demo listings keep their bundled photographs', (tester) async {
    await pumpIterra(tester, location: Routes.product('l01'), settings: editorial());
    final cover = tester.widgetList<Image>(find.descendant(of: find.byType(EdPhoto), matching: find.byType(Image))).first;
    expect((cover.image as ResizeImage).imageProvider, isA<AssetImage>());
    await unmount(tester);
  });
}
