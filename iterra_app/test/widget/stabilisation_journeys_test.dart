import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/repositories/user_repository.dart';
import 'package:iterra/features/search/presentation/screens/results_screen.dart';
import 'package:iterra/features/search/presentation/screens/search_screen.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

void main() {
  testWidgets('searching again from the results does not stack screens', (tester) async {
    await pumpIterra(tester, location: Routes.search);
    await tester.enterText(find.byType(EditableText).first, 'coat');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(find.byType(ResultsScreen), findsOneWidget);

    // Open search from the results bar and run another query.
    await tester.tap(find.text('coat').first);
    await settle(tester);
    expect(find.byType(SearchScreen), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'lamp');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);

    expect(find.byType(ResultsScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(SearchScreen, skipOffstage: false), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('my own public profile has no Report or Block buttons', (tester) async {
    await pumpIterra(tester, location: Routes.seller(UserRepository.meId));
    expect(find.text(en.block), findsNothing);
    expect(find.text(en.report), findsNothing);
    await unmount(tester);
  });

  testWidgets('Arabic also localises Material’s own texts', (tester) async {
    final settings = AppSettingsController(language: AppLanguage.ar);
    await pumpIterra(tester, location: Routes.settings, settings: settings);
    final ctx = tester.element(find.byType(Scaffold).last);
    expect(Localizations.localeOf(ctx).languageCode, 'ar');
    expect(MaterialLocalizations.of(ctx).backButtonTooltip, isNot('Back'));
    expect(Directionality.of(ctx), TextDirection.rtl);
    await unmount(tester);
    settings.dispose();
  });
}
