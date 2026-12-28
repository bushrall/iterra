// The improvements made after the first deployment: category sections and details, the categories page, the Remove button and
// the way to all categories.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/reference/category_catalog.dart';
import 'package:iterra/data/repositories/reference_repository.dart';
import 'package:iterra/editorial/design/ed_palette.dart';
import 'package:iterra/editorial/screens/discovery/ed_categories_screen.dart';
import 'package:iterra/editorial/screens/discovery/ed_results_screen.dart';
import 'package:iterra/editorial/screens/product/ed_edit_listing_screen.dart';
import 'package:iterra/editorial/screens/sell/ed_sell_form_screen.dart';
import 'package:iterra/editorial/widgets/ed_buttons.dart';
import 'package:iterra/editorial/widgets/ed_photo.dart';
import 'package:iterra/features/search/presentation/controllers/listing_search_controller.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:iterra/features/sell/presentation/widgets/category_fields.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

AppSettingsController editorial({AppLanguage language = AppLanguage.en}) => AppSettingsController(design: AppDesign.editorial, language: language);

BuildContext app(WidgetTester tester) => tester.element(find.byType(Navigator).first);

T read<T>(WidgetTester tester) => Provider.of<T>(app(tester), listen: false);

Finder button(String label) => find.byWidgetPredicate((w) => w is EdButton && w.label == label);

Future<void> tapIt(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}

void main() {
  testWidgets('All categories, near the top of the feed, opens the categories page', (tester) async {
    await pumpIterra(tester, location: Routes.home, settings: editorial());
    final f = button(en.edAllCategories).first;
    expect(tester.getRect(f).bottom, lessThan(phoneSize.height * .7), reason: 'seen without scrolling');
    await tester.tap(f);
    await settle(tester);
    expect(find.byType(EdCategoriesScreen), findsOneWidget);
    await unmount(tester);
  });

  group('the photographs never cover the list of categories', () {
    for (final (name, size, language) in [
      ('small phone', const Size(320, 568), AppLanguage.en),
      ('small phone, French', const Size(320, 568), AppLanguage.fr),
      ('phone, Arabic', phoneSize, AppLanguage.ar),
      ('tablet', const Size(820, 1180), AppLanguage.en),
      ('landscape', const Size(844, 390), AppLanguage.en),
    ]) {
      testWidgets(name, (tester) async {
        await pumpIterra(tester, location: Routes.categories, settings: editorial(language: language), size: size);
        final labels = [for (final c in const ReferenceRepository().categories) c.label.of(language).toLowerCase()];
        for (final label in labels) {
          final word = find.text(label);
          if (label != labels.first) await tapIt(tester, word);
          for (final photo in find.byType(EdPhoto).evaluate()) {
            final rect = tester.getRect(find.byWidget(photo.widget));
            for (final other in labels) {
              expect(rect.overlaps(tester.getRect(find.text(other))), isFalse, reason: 'a photo of "$label" covers "$other"');
            }
          }
        }
        await unmount(tester);
      });
    }
  });

  testWidgets('a section of the categories page opens its results', (tester) async {
    await pumpIterra(tester, location: Routes.categories, settings: editorial());
    await tapIt(tester, find.text('phones'));
    await tapIt(tester, find.text('Smartphones'));
    expect(find.byType(EdResultsScreen), findsOneWidget);
    final filters = read<ListingSearchController>(tester).filters;
    expect((filters.categoryId, filters.subcategoryId), ('phones', 'smartphones'));
    await unmount(tester);
  });

  testWidgets('selling a phone: the model follows the brand, and can be typed', (tester) async {
    await pumpIterra(tester, location: Routes.home, settings: editorial());
    final sell = read<SellController>(tester)..startDraft('phones');
    GoRouter.of(app(tester)).push(Routes.sellForm);
    await settle(tester);
    CategoryDetails details() => tester.widget<CategoryFields>(find.byType(CategoryFields)).details;

    // A section, then a brand, are required.
    await tapIt(tester, button(en.publish));
    expect(find.byType(EdSellFormScreen), findsOneWidget);
    await tapIt(tester, find.text('Smartphones'));
    expect(details().subcategoryId, 'smartphones');

    await tapIt(tester, find.text(en.choose).first);
    await tapIt(tester, find.text('Samsung').last);
    expect(details().values['brand'], 'Samsung');

    await tapIt(tester, find.text(en.choose).first);
    expect(find.textContaining('iPhone'), findsNothing);
    expect(find.textContaining('Galaxy'), findsWidgets);
    // A model that is not in the list.
    await tester.enterText(find.byType(EditableText).last, 'zzz');
    await settle(tester);
    await tapIt(tester, find.text('Other').last);
    final typed = find.descendant(of: find.byType(CategoryFields), matching: find.byType(EditableText)).first;
    await tester.ensureVisible(typed);
    await tester.enterText(typed, 'Galaxy Note 4');
    await settle(tester);
    expect(details().values['model'], 'Galaxy Note 4');
    expect(sell.draft, isNotNull);
    await unmount(tester);
  });

  testWidgets('a listing from before the sections can be edited as it is; Remove is dark red and asks first', (tester) async {
    await pumpIterra(tester, location: Routes.home, settings: editorial());
    // Its route only exists in the live app.
    Navigator.of(app(tester)).push(MaterialPageRoute<void>(builder: (_) => const EdEditListingScreen(listingId: 'l09')));
    await settle(tester);
    expect(find.byType(EdEditListingScreen), findsOneWidget);
    expect(tester.widget<CategoryFields>(find.byType(CategoryFields)).details.subcategoryId, isNull);

    final remove = button(en.removeListing);
    await tester.scrollUntilVisible(remove, 300, scrollable: find.descendant(of: find.byType(EdEditListingScreen), matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(remove);
    await settle(tester);
    expect(tester.widget<EdButton>(remove).style, EdButtonStyle.danger);
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance() + .05, b.computeLuminance() + .05);
      return x > y ? x / y : y / x;
    }
    expect(contrast(EdPalette.darkRed, EdPalette.white), greaterThan(7));
    await tester.tap(remove);
    await settle(tester);
    expect(find.text(en.removeListingTitle), findsOneWidget);
    await tapIt(tester, find.text(en.cancel).last);
    expect(find.byType(EdEditListingScreen), findsOneWidget);

    // Nothing changed and no section picked: saving is allowed.
    await tapIt(tester, button(en.saveChanges));
    expect(find.byType(EdEditListingScreen), findsNothing);
    await unmount(tester);
  });
}
