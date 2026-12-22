import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/repositories/reference_repository.dart';
import 'package:iterra/features/home/presentation/screens/home_screen.dart';
import 'package:iterra/features/sell/presentation/screens/sell_form_screen.dart';
import 'package:iterra/features/sell/presentation/screens/upload_screen.dart';
import 'package:iterra/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:iterra/features/system/presentation/screens/states_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

void main() {
  testWidgets('welcome → log in with the demo account → home', (tester) async {
    await pumpIterra(tester, location: Routes.welcome);
    await tapText(tester, en.haveAccount);
    expect(find.text(en.logInWithEmail), findsOneWidget);

    await tester.enterText(find.byType(EditableText).last, SessionController.demoPassword);
    await tapText(tester, en.logInWithEmail);
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(HomeScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a wrong password shows the attempts left', (tester) async {
    await pumpIterra(tester, location: Routes.login);
    await tester.enterText(find.byType(EditableText).last, 'wrong-one');
    await tapText(tester, en.logInWithEmail);
    expect(find.text(en.passwordMismatch(SessionController.maxLoginAttempts - 1)), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('switching to Arabic flips the layout to right-to-left', (tester) async {
    final settings = AppSettingsController();
    await pumpIterra(tester, location: Routes.settingsLanguage, settings: settings);
    await tapText(tester, 'العربية');
    expect(settings.language, AppLanguage.ar);
    final dir = Directionality.of(tester.element(find.byType(Scaffold).last));
    expect(dir, TextDirection.rtl);
    expect(find.text('اللغة'), findsWidgets);
    await unmount(tester);
    settings.dispose();
  });

  testWidgets('the appearance switch turns on the dark theme', (tester) async {
    final settings = AppSettingsController();
    await pumpIterra(tester, location: Routes.settings, settings: settings);
    await tapText(tester, en.appearance);
    expect(settings.themeMode, ThemeMode.dark);
    expect(Theme.of(tester.element(find.byType(Scaffold).last)).brightness, Brightness.dark);
    await unmount(tester);
    settings.dispose();
  });

  testWidgets('notifications: filter chips and mark read', (tester) async {
    await pumpIterra(tester, location: Routes.notifications);
    expect(find.byType(NotificationsScreen), findsOneWidget);
    await tapText(tester, en.kindMatch);
    expect(find.text(en.kindOffer.toUpperCase()), findsNothing);
    await tapText(tester, en.all);
    await tapText(tester, en.markAllRead);
    expect(find.text(en.allMarkedRead), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('sell form: publishing an empty form shows validation errors', (tester) async {
    await pumpIterra(tester, location: Routes.sell);
    await tapText(tester, const ReferenceRepository().categories.first.label.en);
    expect(find.byType(SellFormScreen), findsOneWidget);
    await tapText(tester, en.publish);
    expect(find.text(en.fixErrors), findsOneWidget);
    expect(find.text(en.errRequired), findsWidgets);
    expect(find.byType(UploadScreen), findsNothing);
    await unmount(tester);
  });

  group('every entry of the states index opens without errors', () {
    final entries = StatesScreen.entries(en);
    for (var i = 0; i < entries.length; i++) {
      testWidgets('${i + 1}. ${entries[i].$1}', (tester) async {
        await pumpIterra(tester, location: Routes.states);
        await tapText(tester, entries[i].$1);
        await settle(tester, const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
        expect(find.byType(StatesScreen).hitTestable(), findsNothing);
        await unmount(tester);
      });
    }
  });
}
