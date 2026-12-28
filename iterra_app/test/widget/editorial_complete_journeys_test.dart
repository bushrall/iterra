// Journeys through the screens that were the MVP screens re-themed and are
// now full editorial pages, plus the actions that used to be placeholders
// (chat photos, report tracking, legal pages, share links).

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/mock/mock_activity.dart';
import 'package:iterra/data/mock/mock_conversations.dart';
import 'package:iterra/data/mock/mock_listings.dart';
import 'package:iterra/data/mock/mock_reviews.dart';
import 'package:iterra/data/mock/mock_users.dart';
import 'package:iterra/data/models/conversation.dart';
import 'package:iterra/editorial/screens/discovery/ed_collection_screen.dart';
import 'package:iterra/editorial/screens/handover/ed_handover_screens.dart';
import 'package:iterra/editorial/screens/messages/ed_conversation_screen.dart';
import 'package:iterra/editorial/screens/onboarding/ed_auth_screens.dart';
import 'package:iterra/editorial/screens/onboarding/ed_onboarding_steps.dart';
import 'package:iterra/editorial/screens/profile/ed_account_screens.dart';
import 'package:iterra/editorial/screens/saved/ed_reservation_screen.dart';
import 'package:iterra/editorial/screens/settings/ed_settings_screens.dart';
import 'package:iterra/editorial/screens/system/ed_system_screens.dart';
import 'package:iterra/features/handover/presentation/controllers/handover_controller.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:iterra/features/product/presentation/widgets/report_sheet.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../fakes/fake_photo_services.dart';
import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

AppSettingsController editorial({AppLanguage language = AppLanguage.en, ThemeMode theme = ThemeMode.light}) =>
    AppSettingsController(design: AppDesign.editorial, language: language, themeMode: theme);

T read<T>(WidgetTester tester) => Provider.of<T>(tester.element(find.byType(Navigator).first), listen: false);

typedef Prep = void Function(WidgetTester tester);

void main() {
  // Every route that used to show the re-themed MVP screen now shows its
  // editorial page, in light, dark and Arabic, without layout errors.
  final routes = <(String, Type, Prep?)>[
    (Routes.languagePick, EdLanguagePickScreen, null),
    (Routes.register, EdRegisterScreen, null),
    (Routes.verify, EdVerifyEmailScreen, null),
    (Routes.login, EdLoginScreen, null),
    (Routes.preferences, EdPreferencesScreen, null),
    (Routes.notificationPermission, EdNotificationPermissionScreen, null),
    (Routes.collection('winter'), EdCollectionScreen, null),
    (Routes.conversation('c1'), EdConversationScreen, null),
    (Routes.conversation('c6'), EdConversationScreen, null),
    (Routes.reservation('l05'), EdReservationScreen, null),
    (Routes.handover, EdHandoverPrepScreen, (t) => read<HandoverController>(t).start('l05')),
    (Routes.handoverShowCode, EdShowCodeScreen, (t) => read<HandoverController>(t).start('l05')),
    (Routes.handoverScan, EdScanCodeScreen, (t) => read<HandoverController>(t).start('l05')),
    (Routes.handoverEnterCode, EdEnterCodeScreen, (t) => read<HandoverController>(t).start('l05')),
    (Routes.handoverCameraDenied, EdCameraDeniedScreen, null),
    (Routes.handoverWaiting, EdHandoverWaitingScreen, (t) => read<HandoverController>(t).start('l05')),
    (Routes.handoverSuccess, EdHandoverSuccessScreen, (t) => read<HandoverController>(t)..start('l05')..complete()),
    (Routes.handoverExpired, EdCodeExpiredScreen, (t) => read<HandoverController>(t).start('l05')),
    (Routes.review, EdReviewScreen, (t) => read<HandoverController>(t).startReview(mockTransactions.firstWhere((r) => !r.rated))),
    (Routes.transactions, EdTransactionsScreen, null),
    (Routes.notifications, EdNotificationsScreen, null),
    (Routes.settings, EdSettingsScreen, null),
    (Routes.settingsLanguage, EdLanguageSettingsScreen, null),
    (Routes.settingsNotifications, EdNotificationSettingsScreen, null),
    (Routes.settingsPrivacy, EdPrivacySettingsScreen, null),
    (Routes.blocked, EdBlockedPeopleScreen, null),
    (Routes.terms, EdLegalScreen, null),
    (Routes.privacy, EdLegalScreen, null),
    (Routes.reportSent, EdReportSentScreen, null),
    (Routes.states, EdStatesScreen, null),
    (Routes.networkError, EdNetworkErrorScreen, null),
  ];

  for (final (label, settings) in [
    ('light', () => editorial()),
    ('dark', () => editorial(theme: ThemeMode.dark)),
    ('arabic', () => editorial(language: AppLanguage.ar)),
  ]) {
    testWidgets('every new editorial page opens cleanly ($label)', (tester) async {
      await pumpIterra(tester, location: Routes.home, settings: settings());
      for (final (route, type, prep) in routes) {
        prep?.call(tester);
        GoRouter.of(tester.element(find.byType(Navigator).first)).push(route);
        await settle(tester, const Duration(milliseconds: 900));
        expect(find.byType(type), findsWidgets, reason: route);
        expect(tester.takeException(), isNull, reason: route);
        GoRouter.of(tester.element(find.byType(Navigator).first)).go(Routes.home);
        await settle(tester, const Duration(milliseconds: 500));
        read<HandoverController>(tester).stopCountdown();
      }
      await unmount(tester);
    });
  }

  testWidgets('editorial chat: a typed message and a photo from the gallery are sent', (tester) async {
    final photos = FakePhotos();
    await pumpIterra(tester, location: Routes.conversation('c1'), settings: editorial(), photos: photos.services);
    final deals = read<ConversationsController>(tester);
    final before = deals.messages('c1').length;

    await tester.enterText(find.byType(EditableText).last, 'Is it still available?');
    await tester.tap(find.bySemanticsLabel(en.sendMessage).last);
    await settle(tester);
    expect(deals.messages('c1').whereType<TextMessage>().last.text.en, 'Is it still available?');

    photos.picker.willReturn([photos.galleryPhoto('chat.jpg', seed: 3)]);
    await tester.tap(find.bySemanticsLabel(en.attachPhoto).last);
    await settle(tester);
    final sent = deals.messages('c1').last;
    expect(sent, isA<PhotoMessage>());
    expect((sent as PhotoMessage).filePath, isNotNull);
    expect(deals.messages('c1').length, before + 2);
    expect(find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith(en.photo)), findsWidgets, reason: 'the photo is drawn in the thread');
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('editorial report: the listing report is recorded, confirmed and listed under My reports', (tester) async {
    await pumpIterra(tester, location: Routes.product('l01'), settings: editorial());
    final reports = read<ReportsController>(tester);
    expect(reports.all, hasLength(1), reason: 'the seeded sample report');

    showReportSheet(tester.element(find.byType(Scaffold).last), listingId: 'l01');
    await settle(tester);
    await tester.tap(find.text(reportReasons(en)[1]));
    await tester.pump();
    await tester.enterText(find.byType(EditableText).last, 'Photos are from a catalogue');
    await tapText(tester, en.sendReport);

    expect(reports.all, hasLength(2));
    final r = reports.latest!;
    expect(r.id, 'RPT-2292');
    expect(r.listingId, 'l01');
    expect(r.reason, 'prohibited');
    expect(r.details, 'Photos are from a catalogue');
    expect(find.byType(EdReportSentScreen), findsOneWidget);
    expect(find.textContaining('RPT-2292'), findsWidgets);

    GoRouter.of(tester.element(find.byType(Navigator).first)).go(Routes.settings);
    await settle(tester);
    await tapText(tester, en.myReports);
    expect(find.text(en.reportsUnderReview(2)), findsWidgets, reason: 'the row and the sheet count both reports');
    expect(find.textContaining('2292'), findsWidgets);
    expect(find.text(reportReasons(en)[1]), findsWidgets);
    await unmount(tester);
  });

  testWidgets('editorial settings: Terms and Privacy open real pages', (tester) async {
    await pumpIterra(tester, location: Routes.settings, settings: editorial());
    await tapText(tester, en.termsOfService);
    expect(find.byType(EdLegalScreen), findsOneWidget);
    expect(find.text(en.termsSections.first.$1), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('editorial language page switches the whole app to Arabic', (tester) async {
    final settings = editorial();
    await pumpIterra(tester, location: Routes.settingsLanguage, settings: settings);
    await tapText(tester, AppLanguage.ar.nativeName);
    expect(settings.language, AppLanguage.ar);
    expect(Directionality.of(tester.element(find.byType(EdLanguageSettingsScreen))), TextDirection.rtl);
    await unmount(tester);
  });

  testWidgets('editorial collection share copies a real link', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pumpIterra(tester, location: Routes.product('l01'), settings: editorial());
    await tester.tap(find.bySemanticsLabel(en.share).first);
    await settle(tester);
    expect(copied, 'https://iterra.dz/p/l01');
    await unmount(tester);
  });

  group('demo members', () {
    test('Thoraya Hamadache and Bouchra Allali are single, complete accounts', () {
      for (final (id, name) in [('u1', 'Thoraya Hamadache'), ('u2', 'Bouchra Allali')]) {
        expect(mockUsers.values.where((u) => u.name == name).map((u) => u.id), [id], reason: 'one account each');
        expect(mockListings.where((l) => l.sellerId == id), isNotEmpty, reason: '$name sells');
        expect(buildMockConversations().where((c) => c.userId == id), isNotEmpty, reason: '$name has a chat');
        expect(mockReviews.where((r) => r.authorId == id || r.subjectId == id), isNotEmpty, reason: '$name has reviews');
      }
    });

    test('members with a photo each have their own, and every photo exists', () {
      final avatars = mockUsers.values.map((u) => u.avatar).where((a) => a.isNotEmpty).toList();
      expect(mockUsers['u1']!.avatar, isEmpty, reason: 'Thoraya has no profile photo');
      expect(mockUsers['u2']!.avatar, isEmpty, reason: 'Bouchra has no profile photo');
      expect(avatars.toSet(), hasLength(avatars.length), reason: 'no two members share a face');
      for (final a in avatars) {
        expect(File(a).existsSync(), isTrue, reason: a);
      }
    });
  });
}
