import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:iterra/app/routes/main_shell.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/editorial/screens/discovery/ed_categories_screen.dart';
import 'package:iterra/editorial/screens/discovery/ed_results_screen.dart';
import 'package:iterra/editorial/screens/discovery/ed_search_screen.dart';
import 'package:iterra/editorial/screens/home/ed_home_screen.dart';
import 'package:iterra/editorial/screens/messages/ed_inbox_screen.dart';
import 'package:iterra/editorial/screens/onboarding/ed_welcome_screen.dart';
import 'package:iterra/editorial/screens/product/ed_gallery_screen.dart';
import 'package:iterra/editorial/screens/product/ed_product_screen.dart';
import 'package:iterra/editorial/screens/product/ed_seller_screen.dart';
import 'package:iterra/editorial/screens/profile/ed_me_screen.dart';
import 'package:iterra/editorial/screens/saved/ed_saved_screen.dart';
import 'package:iterra/editorial/screens/sell/ed_sell_category_screen.dart';
import 'package:iterra/editorial/screens/sell/ed_sell_form_screen.dart';
import 'package:iterra/editorial/widgets/ed_navigation.dart';
import 'package:iterra/editorial/widgets/ed_products.dart';
import 'package:iterra/features/saved/presentation/controllers/favorites_controller.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

AppSettingsController editorial({AppLanguage language = AppLanguage.en, ThemeMode theme = ThemeMode.light}) =>
    AppSettingsController(design: AppDesign.editorial, language: language, themeMode: theme);

/// Every route the editorial design rebuilt, with the screen it must show.
final routes = <String, Type>{
  Routes.home: EdHomeScreen,
  Routes.categories: EdCategoriesScreen,
  Routes.search: EdSearchScreen,
  Routes.results: EdResultsScreen,
  Routes.product('l01'): EdProductScreen,
  Routes.product('l05'): EdProductScreen,
  Routes.gallery('l01'): EdGalleryScreen,
  Routes.seller('u1'): EdSellerScreen,
  Routes.saved: EdSavedScreen,
  '${Routes.saved}?tab=searches': EdSavedScreen,
  '${Routes.saved}?tab=res': EdSavedScreen,
  Routes.inbox: EdInboxScreen,
  Routes.me: EdMeScreen,
  '${Routes.me}?tab=drafts': EdMeScreen,
  Routes.sell: EdSellCategoryScreen,
};

Future<void> sweep(WidgetTester tester, AppSettingsController Function() settings, {Size size = phoneSize}) async {
  for (final e in routes.entries) {
    await pumpIterra(tester, location: e.key, settings: settings(), size: size);
    expect(find.byType(e.value), findsOneWidget, reason: e.key);
    expect(tester.takeException(), isNull, reason: e.key);
    // Scroll the page to the end so every section is built and laid out.
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await tester.drag(scrollables.first, const Offset(0, -6000));
      await settle(tester, const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull, reason: '${e.key} (scrolled)');
    }
    await unmount(tester);
  }
}

void main() {
  testWidgets('the editorial design shows its own shell and screens on every rebuilt route (light)', (tester) async {
    await sweep(tester, editorial);
  });

  testWidgets('every rebuilt route lays out in dark mode', (tester) async {
    await sweep(tester, () => editorial(theme: ThemeMode.dark));
  });

  testWidgets('every rebuilt route lays out right to left in Arabic', (tester) async {
    await sweep(tester, () => editorial(language: AppLanguage.ar));
  });

  testWidgets('every rebuilt route lays out on a small phone in French', (tester) async {
    await sweep(tester, () => editorial(language: AppLanguage.fr), size: const Size(360, 640));
  });

  testWidgets('the welcome screen is the editorial one', (tester) async {
    await pumpIterra(tester, location: Routes.welcome, settings: editorial());
    expect(find.byType(EdWelcomeScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the design can be switched at runtime from Settings, both ways', (tester) async {
    final settings = editorial();
    await pumpIterra(tester, location: Routes.settings, settings: settings);
    await tapText(tester, en.designRow);
    expect(settings.design, AppDesign.legacy);
    await tapText(tester, en.designRow);
    expect(settings.design, AppDesign.editorial);
    await unmount(tester);
  });

  testWidgets('switching the design swaps the shell and keeps the current tab', (tester) async {
    final settings = editorial();
    await pumpIterra(tester, location: Routes.inbox, settings: settings);
    expect(find.byType(EdMainShell), findsOneWidget);
    expect(find.byType(EdInboxScreen), findsOneWidget);
    settings.setDesign(AppDesign.legacy);
    await settle(tester);
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byType(EdMainShell), findsNothing);
    expect(find.byType(EdInboxScreen), findsNothing);
    settings.setDesign(AppDesign.editorial);
    await settle(tester);
    expect(find.byType(EdInboxScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the heart on a product saves it to favourites', (tester) async {
    await pumpIterra(tester, location: Routes.product('l01'), settings: editorial());
    final favourites = Provider.of<FavoritesController>(tester.element(find.byType(EdProductScreen)), listen: false);
    final before = favourites.isFavourite('l01');
    await tester.tap(find.byType(EdHeart).first);
    await settle(tester);
    expect(favourites.isFavourite('l01'), !before);
    await unmount(tester);
  });

  testWidgets('the sell form refuses to publish an empty listing and saves a draft', (tester) async {
    await pumpIterra(tester, location: Routes.home, settings: editorial());
    final context = tester.element(find.byType(EdHomeScreen));
    final sell = Provider.of<SellController>(context, listen: false);
    sell.startDraft('clothing');
    GoRouter.of(context).push(Routes.sellForm);
    await settle(tester);
    expect(find.byType(EdSellFormScreen), findsOneWidget);

    await tester.tap(find.text(en.publish.toUpperCase()));
    await settle(tester);
    // Still on the form, with the required-field errors shown.
    expect(find.byType(EdSellFormScreen), findsOneWidget);
    expect(find.text(en.errRequired, skipOffstage: false), findsWidgets);

    await tester.tap(find.text(en.saveDraft.toUpperCase()));
    await settle(tester);
    expect(find.byType(EdSellFormScreen), findsNothing);
    await unmount(tester);
  });

  testWidgets('the original design is untouched when the editorial one is off', (tester) async {
    await pumpIterra(tester, location: Routes.home);
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byType(EdHomeScreen), findsNothing);
    await unmount(tester);
  });
}
