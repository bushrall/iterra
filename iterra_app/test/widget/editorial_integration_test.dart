import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/app.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/data/local/session_local_data_source.dart';
import 'package:iterra/editorial/design/ed_theme.dart';
import 'package:iterra/editorial/screens/home/ed_home_screen.dart';
import 'package:iterra/editorial/screens/onboarding/ed_welcome_screen.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_listing_api_service.dart';
import '../helpers.dart';

/// The editorial design on top of the features added after it was drawn:
/// the saved demo session (launch without a start route) and language
/// switching with right-to-left Arabic.
void main() {
  Future<void> launchEditorial(WidgetTester tester) async {
    SharedPreferences.resetStatic();
    tester.view.physicalSize = phoneSize * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // As main() does: no start route, editorial design.
    await tester.pumpWidget(IterraApp(design: AppDesign.editorial, listingApi: FakeListingApiService(), database: testDatabase(), simulatePhotos: true));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await settle(tester);
  }

  testWidgets('first launch opens the editorial Welcome', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await launchEditorial(tester);
    expect(find.byType(EdWelcomeScreen), findsOneWidget);
    expect(Theme.of(tester.element(find.byType(EdWelcomeScreen))).extension<EdTheme>(), isNotNull);
    await unmount(tester);
  });

  testWidgets('a saved session opens the editorial Home directly, never Welcome', (tester) async {
    SharedPreferences.setMockInitialValues({
      SharedPrefsSessionLocalDataSource.signedInKey: true,
      SharedPrefsSessionLocalDataSource.emailKey: 'meriem.a@mail.dz',
      SharedPrefsSessionLocalDataSource.displayNameKey: 'Meriem Amrani',
    });
    await launchEditorial(tester);
    expect(find.byType(EdWelcomeScreen), findsNothing);
    expect(find.byType(EdHomeScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('language switch on the editorial Welcome: Arabic turns the page right to left, and back', (tester) async {
    final settings = AppSettingsController(design: AppDesign.editorial);
    await pumpIterra(tester, location: Routes.welcome, settings: settings);
    TextDirection dir() => Directionality.of(tester.element(find.byType(EdWelcomeScreen)));
    expect(dir(), TextDirection.ltr);

    await tester.tap(find.bySemanticsLabel(AppLanguage.ar.nativeName));
    await settle(tester);
    expect(settings.language, AppLanguage.ar);
    expect(dir(), TextDirection.rtl);
    expect(tester.takeException(), isNull);

    await tester.tap(find.bySemanticsLabel(AppLanguage.fr.nativeName));
    await settle(tester);
    expect(settings.language, AppLanguage.fr);
    expect(dir(), TextDirection.ltr);
    await unmount(tester);
  });
}
