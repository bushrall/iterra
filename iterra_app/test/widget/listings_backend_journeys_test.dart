import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/reference/category_catalog.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/repositories/reference_repository.dart';
import 'package:iterra/features/product/presentation/screens/product_screen.dart';
import 'package:iterra/features/sell/presentation/screens/published_screen.dart';
import 'package:iterra/features/sell/presentation/screens/upload_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_listing_api_service.dart';
import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

Future<void> scrollTo(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
  await settle(tester);
}

void main() {
  testWidgets('Home shows the backend listings under "Just listed" and opens one', (tester) async {
    final api = FakeListingApiService();
    await api.createListing(const NewListing(
      title: 'Brass desk lamp',
      description: 'Works, warm light.',
      price: 2500,
      categoryId: 'home',
      condition: ItemCondition.good,
      wilayaId: 'alger',
      sellerId: 'me',
      openToOffers: true,
      photoCount: 2,
    ));
    await pumpIterra(tester, location: Routes.home, listingApi: api);
    expect(api.fetchCalls, 1);
    // A backend listing joins the shared catalogue, so it can also appear in
    // other Home sections (under-budget rail, "New near you").
    await scrollTo(tester, find.text('Just listed'));
    final inJustListed = find.descendant(
      of: find.ancestor(of: find.text('Just listed'), matching: find.byType(Column)).first,
      matching: find.text('Brass desk lamp'),
    );
    expect(inJustListed, findsOneWidget);

    await tester.ensureVisible(inJustListed);
    await settle(tester);
    await tester.tap(inJustListed);
    await settle(tester);
    expect(find.byType(ProductScreen), findsOneWidget);
    expect(find.text('Works, warm light.'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('an empty backend shows the empty message', (tester) async {
    await pumpIterra(tester, location: Routes.home, listingApi: FakeListingApiService());
    await scrollTo(tester, find.text(en.justListedEmpty));
    expect(find.text(en.justListedEmpty), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('an unreachable backend shows the error, and Try again reloads', (tester) async {
    final api = FakeListingApiService()..failWith = const ApiException(ApiErrorKind.network, 'refused');
    await pumpIterra(tester, location: Routes.home, listingApi: api);
    await scrollTo(tester, find.text(en.listingsUnavailable));
    expect(find.text(en.listingsUnavailableNetwork), findsOneWidget);

    api.failWith = null;
    await tester.tap(find.text(en.tryAgain));
    await settle(tester);
    expect(api.fetchCalls, 2);
    expect(find.text(en.listingsUnavailable), findsNothing);
    expect(find.text(en.justListedEmpty), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('publishing through the sell form stores the listing on the backend', (tester) async {
    final api = FakeListingApiService();
    await pumpIterra(tester, location: Routes.sell, listingApi: api);
    await tapText(tester, const ReferenceRepository().categories.first.label.en);

    await tapText(tester, CategoryCatalog.of('clothing').subcategories.first.label.en); // required for a new listing
    final fields = find.byType(EditableText);
    await tester.enterText(fields.first, 'Camel wool coat');
    await tester.enterText(fields.last, '4800');
    await settle(tester);
    await tapText(tester, en.publish);
    expect(find.byType(UploadScreen), findsOneWidget);

    await settle(tester, const Duration(seconds: 10));
    expect(find.byType(PublishedScreen), findsOneWidget);
    expect(api.created.single.title, 'Camel wool coat');
    expect(api.created.single.price, 4800);

    await tapText(tester, en.viewListing);
    expect(find.byType(ProductScreen), findsOneWidget);
    expect(find.text('Camel wool coat'), findsWidgets);
    await unmount(tester);
  });

  testWidgets('a backend failure while publishing shows the failed state with retry', (tester) async {
    final api = FakeListingApiService()..failWith = const ApiException(ApiErrorKind.server, 'HTTP 503');
    await pumpIterra(tester, location: Routes.sell, listingApi: api);
    await tapText(tester, const ReferenceRepository().categories.first.label.en);
    await tapText(tester, CategoryCatalog.of('clothing').subcategories.first.label.en); // required for a new listing
    final fields = find.byType(EditableText);
    await tester.enterText(fields.first, 'Camel wool coat');
    await tester.enterText(fields.last, '4800');
    await settle(tester);
    await tapText(tester, en.publish);
    await settle(tester, const Duration(seconds: 10));

    expect(find.byType(UploadScreen), findsOneWidget);
    expect(find.text(en.publishServerFailedBody), findsOneWidget);
    api.failWith = null;
    await tapText(tester, en.retryNow);
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(PublishedScreen), findsOneWidget);
    expect(api.created.length, 1);
    await unmount(tester);
  });
}
