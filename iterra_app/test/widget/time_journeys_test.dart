import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/core/utils/app_clock.dart';
import 'package:iterra/data/repositories/user_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

const en = AppStrings(AppLanguage.en);

/// Journeys for the second stabilisation pass, with the clock pinned to
/// Wednesday 3 December 2025, 16:00.
void main() {
  setUp(() => AppClock.pin(DateTime(2025, 12, 3, 16)));
  tearDown(AppClock.reset);

  testWidgets('the reservation sheet shows the real deadline and meeting time', (tester) async {
    await pumpIterra(tester, location: Routes.reservation('l05'));
    expect(find.text('04.12 · 18:00'), findsOneWidget);
    expect(find.text('Thu 04.12 · 17:00', skipOffstage: false), findsOneWidget);
    expect(find.text(en.hoursLeftExtend(26)), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the chat shows the hold as "tomorrow" and the agreed time', (tester) async {
    await pumpIterra(tester, location: Routes.conversation('c2'));
    expect(find.textContaining('tomorrow 18:00', findRichText: true), findsWidgets);
    expect(find.text('Thu 04.12 · 17:00', skipOffstage: false), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a meeting suggested for Saturday shows Saturday, everywhere', (tester) async {
    await pumpIterra(tester, location: Routes.conversation('c3'));
    await tapText(tester, en.suggestMeetingSpot);
    await tapText(tester, en.sat11);
    await tapText(tester, en.sendSuggestion);
    expect(find.text('Sat 06.12 · 11:00', skipOffstage: false), findsOneWidget);
    await tester.pump(const Duration(seconds: 5)); // the seller agrees
    await settle(tester);
    await unmount(tester);
  });

  testWidgets('saved reservations show the agreed day and time', (tester) async {
    await pumpIterra(tester, location: '${Routes.saved}?tab=res');
    expect(find.textContaining('Thu 17:00', skipOffstage: false), findsWidgets);
    await unmount(tester);
  });

  testWidgets('a member without reviews shows no rating bars', (tester) async {
    await pumpIterra(tester, location: Routes.seller('u10'));
    await tester.scrollUntilVisible(find.text(en.noWrittenReviews), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('84%', skipOffstage: false), findsNothing);
    await unmount(tester);
  });

  testWidgets('my reply rate still shows on my page', (tester) async {
    await pumpIterra(tester, location: Routes.me);
    expect(find.text('96%'), findsOneWidget);
    expect(UserRepository.meId, 'me');
    await unmount(tester);
  });
}
