import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:iterra/app/app.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/local/session_local_data_source.dart';
import 'package:iterra/features/home/presentation/screens/home_screen.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:iterra/features/onboarding/presentation/screens/language_pick_screen.dart';
import 'package:iterra/features/onboarding/presentation/screens/welcome_screen.dart';
import 'package:iterra/shared/widgets/inputs/code_input.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:iterra/features/settings/presentation/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fakes/fake_listing_api_service.dart';
import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

final launchScreen = find.byKey(const ValueKey('launch-screen'));

/// Launches the app the way `main()` does: no start route, so it restores
/// the saved session and picks Home or Welcome itself. Each call drops the
/// in-memory preferences first, like a process that was killed and started
/// again (the saved values stay).
Future<void> launchIterra(WidgetTester tester, {SessionController? session}) async {
  SharedPreferences.resetStatic();
  tester.view.physicalSize = phoneSize * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(IterraApp(session: session, listingApi: FakeListingApiService(), database: testDatabase()));
}

/// Pumps frame by frame until the first real screen is up, failing if
/// Welcome is ever on screen when [welcomeAllowed] is false.
Future<void> settleLaunch(WidgetTester tester, {required bool welcomeAllowed}) async {
  for (var i = 0; i < 100; i++) {
    if (!welcomeAllowed) expect(find.byType(WelcomeScreen), findsNothing, reason: 'Welcome flashed at frame $i');
    await tester.pump(const Duration(milliseconds: 16));
  }
  await settle(tester);
}

Future<bool?> storedSignedIn() async {
  SharedPreferences.resetStatic();
  return (await SharedPreferences.getInstance()).getBool(SharedPrefsSessionLocalDataSource.signedInKey);
}

/// Store whose read finishes only when the test says so (a slow disk).
class _SlowStore implements SessionLocalDataSource {
  final gate = Completer<StoredSession?>();
  @override
  Future<StoredSession?> read() => gate.future;
  @override
  Future<void> save(StoredSession session) async {}
  @override
  Future<void> clear() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
  });

  testWidgets('first launch shows Welcome', (tester) async {
    await launchIterra(tester);
    await settleLaunch(tester, welcomeAllowed: true);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    await unmount(tester);
  });

  testWidgets('log in → restart → Home directly, Welcome never shown → log out → restart → Welcome', (tester) async {
    // 1. First launch, log in through the real screens.
    await launchIterra(tester);
    await settleLaunch(tester, welcomeAllowed: true);
    await tapText(tester, en.haveAccount);
    await tester.enterText(find.byType(EditableText).last, SessionController.demoPassword);
    await tapText(tester, en.logInWithEmail);
    await settle(tester, const Duration(seconds: 3));
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(await storedSignedIn(), isTrue);

    // 2. Close the app completely and open it again.
    await unmount(tester);
    await launchIterra(tester);
    expect(launchScreen, findsOneWidget, reason: 'first frame waits for the saved session');
    await settleLaunch(tester, welcomeAllowed: false);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(en.haveAccount), findsNothing);
    expect(find.text(en.continueWithEmail), findsNothing);

    // 3. Restarting again still lands on Home.
    await unmount(tester);
    await launchIterra(tester);
    await settleLaunch(tester, welcomeAllowed: false);
    expect(find.byType(HomeScreen), findsOneWidget);

    // 4. Log out from Settings: Welcome at once, saved session gone.
    GoRouter.of(tester.element(find.byType(HomeScreen))).push(Routes.settings);
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tapText(tester, en.logOut);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(await storedSignedIn(), isNull);

    // 5. A new launch after logout shows Welcome.
    await unmount(tester);
    await launchIterra(tester);
    await settleLaunch(tester, welcomeAllowed: true);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    await unmount(tester);
  });

  testWidgets('register → verify code → restart → Home with the registered name', (tester) async {
    await launchIterra(tester);
    await settleLaunch(tester, welcomeAllowed: true);
    await tapText(tester, en.continueWithEmail);
    await tester.enterText(find.byType(EditableText).first, 'Lina B.');
    await tester.enterText(find.byType(EditableText).last, 'a-long-password');
    await tapText(tester, en.createAccount);
    await settle(tester);
    for (final d in SessionController.demoVerificationCode.split('')) {
      await tester.tap(find.descendant(of: find.byType(NumericKeypad), matching: find.text(d)));
      await tester.pump();
    }
    await settle(tester);
    expect(find.byType(LanguagePickScreen), findsOneWidget);
    expect(await storedSignedIn(), isTrue);

    await unmount(tester);
    final session = SessionController();
    await launchIterra(tester, session: session);
    await settleLaunch(tester, welcomeAllowed: false);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(session.signedIn, isTrue);
    expect(session.displayName, 'Lina B.');
    await unmount(tester);
    session.dispose();
  });

  testWidgets('Google sign-in (simulated) → restart → Home', (tester) async {
    await launchIterra(tester);
    await settleLaunch(tester, welcomeAllowed: true);
    await tapText(tester, en.continueGoogle);
    expect(find.byType(LanguagePickScreen), findsOneWidget);

    await unmount(tester);
    await launchIterra(tester);
    await settleLaunch(tester, welcomeAllowed: false);
    expect(find.byType(HomeScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('while the saved session loads, neither Welcome nor Home is shown', (tester) async {
    final store = _SlowStore();
    final session = SessionController(store: store);
    await launchIterra(tester, session: session);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(launchScreen, findsOneWidget);
      expect(find.byType(WelcomeScreen), findsNothing);
      expect(find.byType(HomeScreen), findsNothing);
    }
    store.gate.complete(const StoredSession(email: SessionController.demoEmail, displayName: 'Meriem A.'));
    await settleLaunch(tester, welcomeAllowed: false);
    expect(launchScreen, findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
    await unmount(tester);
    session.dispose();
  });

  testWidgets('the loading page follows the dark theme and Arabic direction', (tester) async {
    final store = _SlowStore();
    final session = SessionController(store: store);
    SharedPreferences.resetStatic();
    tester.view.physicalSize = phoneSize * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final settings = AppSettingsController(language: AppLanguage.ar, themeMode: ThemeMode.dark);
    await tester.pumpWidget(IterraApp(session: session, settings: settings, listingApi: FakeListingApiService(), database: testDatabase()));
    await tester.pump();
    final ctx = tester.element(launchScreen);
    expect(Theme.of(ctx).brightness, Brightness.dark);
    expect(Directionality.of(ctx), TextDirection.rtl);
    store.gate.complete(null);
    await settleLaunch(tester, welcomeAllowed: true);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    await unmount(tester);
    session.dispose();
    settings.dispose();
  });
}
