import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/launch_animation.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/core/notifications/phone_notifications.dart';
import 'package:iterra/core/notifications/push_inbox.dart';
import 'package:iterra/editorial/widgets/ed_phone_permission.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:iterra/app/theme/light_theme.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Files without a readable animation.
class _NoAnimation extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) =>
      key.endsWith('.json') && key.contains('splash') ? Future.value(ByteData.sublistView(utf8.encode('not an animation'))) : rootBundle.load(key);
}

void main() {
  group('launch animation', () {
    final overlay = find.byKey(const ValueKey('launch-animation'));

    Future<ValueNotifier<bool>> launch(WidgetTester tester, {AssetBundle? assets}) async {
      final ready = ValueNotifier(false);
      addTearDown(ready.dispose);
      await tester.pumpWidget(LaunchAnimation(ready: ready, assets: assets, child: const MaterialApp(home: Text('Home'))));
      // The file is read outside of the test's clock.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      await tester.pump();
      return ready;
    }

    testWidgets('plays, waits for the first screen, then leaves', (tester) async {
      final ready = await launch(tester);
      expect(find.byType(Lottie), findsOneWidget);
      final first = tester.widget<Lottie>(find.byType(Lottie)).controller!;
      await tester.pump(const Duration(seconds: 1));
      expect(first.value, inInclusiveRange(.3, .6), reason: 'half way');
      await tester.pump(const Duration(seconds: 5));
      expect(first.value, moreOrLessEquals(120 / 136), reason: 'the finished logo stays');
      expect(overlay, findsOneWidget);
      ready.value = true;
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(overlay, findsNothing);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('a first screen that is ready early does not cut it', (tester) async {
      final ready = await launch(tester);
      ready.value = true;
      await tester.pump(const Duration(seconds: 1));
      expect(overlay, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1100));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(overlay, findsNothing);
    });

    testWidgets('the still logo takes over when the file cannot be read', (tester) async {
      final ready = await launch(tester, assets: _NoAnimation());
      expect(find.byType(Lottie), findsNothing);
      expect(find.byType(SvgPicture), findsOneWidget);
      ready.value = true;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(overlay, findsNothing);
    });

    testWidgets('reduced motion: the still logo, and no wait', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final ready = await launch(tester);
      expect(find.byType(Lottie), findsNothing);
      expect(find.byType(SvgPicture), findsOneWidget);
      ready.value = true;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(overlay, findsNothing);
    });
  });

  group('notification permission', () {
    const channel = MethodChannel('dz.iterra/notifications');
    const s = AppStrings(AppLanguage.en);
    late String state;
    late List<String> calls;

    Future<PhoneNotifications> show(WidgetTester tester, String now, {String answer = 'granted'}) async {
      state = now;
      calls = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'request') state = answer;
        return call.method == 'openSettings' ? true : state;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      final phone = PhoneNotifications();
      addTearDown(phone.dispose);
      await phone.check();
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: phone),
          ChangeNotifierProvider(create: (_) => AppSettingsController(language: AppLanguage.en)),
        ],
        child: MaterialApp(theme: buildLightTheme(arabic: false, editorial: true), home: const Scaffold(body: EdPhonePermission())),
      ));
      await tester.pump();
      return phone;
    }

    Finder label(String t) => find.byWidgetPredicate((w) => w is Text && w.data?.toLowerCase() == t.toLowerCase());

    testWidgets('never answered: the system dialog, only after a tap', (tester) async {
      await show(tester, 'notAsked');
      expect(calls, ['status'], reason: 'looking does not ask');
      await tester.tap(label(s.enableNotifications));
      await tester.pumpAndSettle();
      expect(calls, ['status', 'request']);
      expect(find.text(s.permAllowed), findsOneWidget);
      expect(label(s.enableNotifications), findsNothing, reason: 'nothing left to ask');
    });

    testWidgets('refused: the way to the phone settings, and no other request', (tester) async {
      final phone = await show(tester, 'notAsked', answer: 'denied');
      await tester.tap(label(s.enableNotifications));
      await tester.pumpAndSettle();
      expect(find.text(s.permRefused), findsOneWidget);
      await tester.tap(label(s.openPhoneSettings));
      await tester.pumpAndSettle();
      expect(calls, ['status', 'request', 'openSettings']);
      // Allowed there: seen when the app comes back.
      state = 'granted';
      await phone.check();
      await tester.pumpAndSettle();
      expect(find.text(s.permAllowed), findsOneWidget);
    });
  });

  test('a tapped notification opens the page it is about', () {
    String? to(Map<String, String> data) => PushInbox.routeOf(data);
    expect(to({'kind': 'message', 'conversation_id': '4'}), '/chat/c4');
    expect(to({'kind': 'reservation_requested', 'conversation_id': '4'}), '/chat/c4');
    expect(to({'kind': 'reservation_confirmed', 'conversation_id': '4', 'listing_id': '2'}), contains('4'));
    expect(to({'kind': 'reservation_requested'}), '/reservation-requests');
    for (final kind in ['report_updated', 'account_warning', 'account_restricted', 'account_reinstated', 'listing_taken_down']) {
      expect(to({'kind': kind}), '/notifications');
    }
  });
}
