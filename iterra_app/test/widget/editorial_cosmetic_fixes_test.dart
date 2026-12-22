import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/utils/bidi_text.dart';
import 'package:iterra/editorial/screens/profile/ed_me_screen.dart';
import 'package:iterra/editorial/widgets/ed_layout.dart';
import 'package:iterra/editorial/widgets/ed_text.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:iterra/editorial/screens/settings/ed_settings_screens.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Where the leading edge of character [index] of [text] is drawn, laid out
/// in a paragraph of direction [dir].
double _xOf(String text, int index, TextDirection dir) {
  final tp = TextPainter(text: TextSpan(text: text, style: const TextStyle(fontSize: 20)), textDirection: dir)..layout();
  final boxes = tp.getBoxesForSelection(TextSelection(baseOffset: index, extentOffset: index + 1));
  tp.dispose();
  return boxes.first.left;
}

void main() {
  group('names in a right-to-left page', () {
    test('without isolation the period of "A." jumps in front of the letter (the bug)', () {
      expect(_xOf('A.', 1, TextDirection.rtl), lessThan(_xOf('A.', 0, TextDirection.rtl)));
    });

    test('isolated, "A." keeps the period after the letter in Arabic', () {
      final s = BidiText.isolate('A.');
      // Index 0 is the invisible isolate mark: A is 1, the period 2.
      expect(_xOf(s, 2, TextDirection.rtl), greaterThan(_xOf(s, 1, TextDirection.rtl)));
    });

    test('isolation changes nothing in English or French (left to right)', () {
      final s = BidiText.isolate('A.');
      expect(_xOf(s, 2, TextDirection.ltr), greaterThan(_xOf(s, 1, TextDirection.ltr)));
    });

    test('nameLines puts first name and the rest on two isolated lines', () {
      expect(BidiText.nameLines('Meriem A.'), '\u2068Meriem\u2069\n\u2068A.\u2069');
      expect(BidiText.nameLines('Lina'), '\u2068Lina\u2069');
      expect(BidiText.isolate(''), '');
    });

    for (final lang in AppLanguage.values) {
      testWidgets('the editorial Me page sets the name in ${lang.name} without errors', (tester) async {
        await pumpIterra(tester, location: Routes.me, settings: AppSettingsController(design: AppDesign.editorial, language: lang));
        expect(find.byType(EdMeScreen), findsOneWidget);
        expect(find.bySemanticsLabel('Meriem A.'), findsWidgets, reason: 'screen readers still read the plain name');
        final heading = tester.widgetList<EdMegaLines>(find.byType(EdMegaLines)).firstWhere((w) => w.semanticsLabel == 'Meriem A.');
        expect(
          heading.text,
          lang == AppLanguage.ar ? '\u2068Meriem\u2069\n\u2068A.\u2069' : 'Meriem\nA.',
          reason: 'only the right-to-left page gets the isolate marks; English and French are unchanged',
        );
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }
  });

  group('status bar band', () {
    Future<void> pumpWithInset(WidgetTester tester, String location) async {
      await pumpIterra(tester, location: location, settings: AppSettingsController(design: AppDesign.editorial));
      // Simulate a phone status bar of 24 logical px.
      tester.view.padding = const FakeViewPadding(top: 48);
      addTearDown(tester.view.resetPadding);
      await settle(tester);
    }

    Finder band() => find.descendant(of: find.byType(EdScaffold), matching: find.byWidgetPredicate((w) => w is Positioned && w.height == 24 && w.top == 0));

    testWidgets('editorial pages cover the status bar with the page ground', (tester) async {
      for (final route in [Routes.home, Routes.me, Routes.sell, Routes.saved, Routes.inbox, Routes.search, Routes.categories]) {
        await pumpWithInset(tester, route);
        expect(band(), findsOneWidget, reason: route);
        await unmount(tester);
      }
    });

    testWidgets('the product page shows its band only once the text scrolls up', (tester) async {
      await pumpWithInset(tester, Routes.product('l01'));
      expect(band(), findsOneWidget);
      double opacity() => tester.widget<AnimatedOpacity>(find.descendant(of: band(), matching: find.byType(AnimatedOpacity))).opacity;
      expect(opacity(), 0, reason: 'the photo runs under the status bar');
      await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -900));
      await settle(tester);
      expect(opacity(), 1);
      await unmount(tester);
    });

    testWidgets('without a status bar (tests, screenshots) nothing is added', (tester) async {
      await pumpIterra(tester, location: Routes.home, settings: AppSettingsController(design: AppDesign.editorial));
      expect(find.descendant(of: find.byType(EdScaffold), matching: find.byWidgetPredicate((w) => w is Positioned && w.top == 0 && w.height != null)), findsNothing);
      await unmount(tester);
    });
  });

  group('content text in the other direction', () {
    const english = 'Published from the editorial redesign on the deployed backend.';
    const arabic = 'أشياء تستحق حياة ثانية.';

    test('firstStrong reads the first letter, skipping digits, punctuation and isolates', () {
      expect(BidiText.firstStrong(english), TextDirection.ltr);
      expect(BidiText.firstStrong(arabic), TextDirection.rtl);
      expect(BidiText.firstStrong('“Great seller.”'), TextDirection.ltr);
      expect(BidiText.firstStrong('4 800 — ok'), TextDirection.ltr);
      expect(BidiText.firstStrong('4 800 دج'), TextDirection.rtl);
      expect(BidiText.firstStrong('Élégant'), TextDirection.ltr);
      expect(BidiText.firstStrong('${BidiText.isolate('Meriem A.')} · منذ 2024'), TextDirection.rtl);
      expect(BidiText.firstStrong('\u200Fabc'), TextDirection.rtl);
      expect(BidiText.firstStrong('12 345'), isNull);
      expect(BidiText.firstStrong(''), isNull);
    });

    test('estimate weighs the words, so a brand does not flip an Arabic title', () {
      expect(BidiText.estimate(english), TextDirection.ltr);
      expect(BidiText.estimate(arabic), TextDirection.rtl);
      expect(BidiText.estimate('Nike حذاء رياضي'), TextDirection.rtl);
      expect(BidiText.estimate('iPhone 11 Pro · 256 Go'), TextDirection.ltr);
      expect(BidiText.estimate('Great phone, شكرا'), TextDirection.ltr);
      expect(BidiText.estimate('4 800 · 12'), isNull);
    });

    test('an English sentence in a right-to-left paragraph shows its period first (the bug)', () {
      final end = english.length - 1;
      expect(_xOf(english, end, TextDirection.rtl), lessThan(_xOf(english, 0, TextDirection.rtl)));
      expect(_xOf(english, end, TextDirection.ltr), greaterThan(_xOf(english, 0, TextDirection.ltr)), reason: 'in its own direction the period ends the sentence');
    });

    Future<Text> textIn(WidgetTester tester, TextDirection page, Widget child) async {
      await tester.pumpWidget(Directionality(textDirection: page, child: Center(child: SizedBox(width: 300, child: child))));
      return tester.widget<Text>(find.byType(Text));
    }

    testWidgets('English content in an Arabic page reads left to right, still aligned right', (tester) async {
      final t = await textIn(tester, TextDirection.rtl, const ContentText(english));
      expect(t.data, english, reason: 'the text itself is not changed');
      expect(t.textDirection, TextDirection.ltr);
      expect(t.textAlign, TextAlign.right);
    });

    testWidgets('Arabic content in an English or French page reads right to left, still aligned left', (tester) async {
      final t = await textIn(tester, TextDirection.ltr, const ContentText(arabic, maxLines: 1, overflow: TextOverflow.ellipsis));
      expect(t.textDirection, TextDirection.rtl);
      expect(t.textAlign, TextAlign.left);
      expect(t.maxLines, 1);
    });

    testWidgets('text in the page\'s own direction is a plain Text, as before', (tester) async {
      for (final (page, text) in [(TextDirection.rtl, arabic), (TextDirection.ltr, english), (TextDirection.rtl, '12 345')]) {
        final t = await textIn(tester, page, ContentText(text, textAlign: TextAlign.center));
        expect(t.textDirection, isNull, reason: text);
        expect(t.textAlign, TextAlign.center, reason: text);
      }
    });

    testWidgets('a centred title stays centred', (tester) async {
      final t = await textIn(tester, TextDirection.rtl, const ContentText(english, textAlign: TextAlign.center));
      expect(t.textAlign, TextAlign.center);
      expect(t.textDirection, TextDirection.ltr);
    });

    testWidgets('an explicit direction wins over detection', (tester) async {
      final t = await textIn(tester, TextDirection.rtl, const ContentText('iPhone 11 برو', direction: TextDirection.rtl));
      expect(t.textDirection, isNull, reason: 'same as the page');
    });

    for (final lang in AppLanguage.values) {
      testWidgets('language samples read in their own direction (${lang.name} app)', (tester) async {
        await pumpIterra(tester, location: Routes.settingsLanguage, settings: AppSettingsController(design: AppDesign.editorial, language: lang));
        expect(find.byType(EdLanguageSettingsScreen), findsOneWidget);
        Text sample(String s) => tester.widget<Text>(find.text(s));
        final en = sample('Things deserve a second life.');
        final fr = sample('Les objets méritent une seconde vie.');
        final ar = sample('أشياء تستحق حياة ثانية');
        if (lang.isRtl) {
          expect(en.textDirection, TextDirection.ltr);
          expect(fr.textDirection, TextDirection.ltr);
          expect(ar.textDirection, isNull);
        } else {
          expect(en.textDirection, isNull);
          expect(fr.textDirection, isNull);
          expect(ar.textDirection, TextDirection.rtl);
        }
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });

      testWidgets('translated listing text keeps the page direction (${lang.name})', (tester) async {
        await pumpIterra(tester, location: Routes.product('l01'), settings: AppSettingsController(design: AppDesign.editorial, language: lang));
        final contents = tester.widgetList<Text>(find.descendant(of: find.byType(ContentText), matching: find.byType(Text)));
        expect(contents, isNotEmpty);
        for (final t in contents) {
          expect(t.textDirection, isNull, reason: '"${t.data}" is in the app language, so it renders exactly as before');
        }
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }
  });
}
