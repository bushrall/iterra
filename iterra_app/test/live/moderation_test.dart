// The owner's desk, decisions with their reasons, what the person concerned
// is told, appeals and the log: complete apps against the real backend code.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'live_phones.dart';

void main() {
  late TestServer server;

  setUp(() async {
    if (backendPython.isEmpty) return;
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    server = await TestServer.start();
  });
  tearDown(() async {
    if (backendPython.isNotEmpty) await server.stop();
  });

  void photos() {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
  }

  Matcher refused(String code) => throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  /// Their address confirmed, and the app opened again with the new role.
  Future<void> appoint(Desk desk, LivePhone p) async {
    await server.verify(p.email);
    await desk.restart(p);
    await desk.isAt(p, '/home');
  }

  testWidgets('a listing removed with its reason, contested, and given back by the owner',
      skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 4)), (tester) async {
    photos();
    final seller = LivePhone('Karima', server);
    final owner = LivePhone('Owner', server);
    final reporter = await Neighbour.join(server, 'Reporter');
    final desk = Desk(tester, [seller, owner]);
    final s = owner.s;
    await desk.show();
    await desk.join(seller);
    await desk.join(owner);
    await appoint(desk, owner);
    final item = await seller.sells('Silver bracelet');
    await reporter.api.report(target: 'listing', reason: 'misleading', listingId: item, details: 'It is steel.');

    await desk.open(owner, '/settings');
    await desk.tap(owner, s.moderation);
    await desk.sees(owner, s.deskOutstanding);
    await desk.picture(owner, 'desk');
    await desk.scrollThrough(owner, 'desk');
    await desk.finds(owner, s.recentlyReportedListings);

    // Found by its words, not by others.
    await desk.tap(owner, s.deskReports);
    await desk.sees(owner, s.reportReasonName('misleading'));
    await desk.write(owner, owner.field(s.searchReports), 'zzz');
    await desk.sees(owner, s.noReportsHere.replaceAll('*', ''));
    await desk.write(owner, owner.field(s.searchReports), 'bracelet');
    await desk.sees(owner, s.reportReasonName('misleading'));
    await desk.picture(owner, 'reports');
    await desk.tap(owner, s.targetPeople);
    await desk.sees(owner, s.noReportsHere.replaceAll('*', ''));
    await desk.tap(owner, s.targetListings);
    await desk.tap(owner, s.reportReasonName('misleading'));
    await desk.tap(owner, s.moderationAction('remove_listing'));
    await desk.sees(owner, 'was removed');
    await desk.picture(owner, 'decision');
    await desk.write(owner, owner.field(s.internalNote), 'Steel on the photo.');
    await desk.tap(owner, s.confirmLabel);
    await desk.sees(owner, s.decisionRecorded);
    await expectLater(reporter.api.listing(item), throwsA(isA<ApiException>()));

    // The seller is told what and why, not by whom.
    await desk.open(seller, '/notifications');
    await desk.sees(seller, 'Silver bracelet');
    await desk.picture(seller, 'told');
    await desk.tapOn(seller, seller.containing('Silver bracelet'), 'the notification');
    await desk.isAt(seller, '/settings/decisions');
    await desk.sees(seller, s.ruleText('misleading'));
    expect(seller.screen, isNot(contains('Reporter')));
    expect(seller.screen, isNot(contains('Steel on the photo')));
    await desk.picture(seller, 'decisions');
    await desk.tap(seller, s.appealAction);
    await desk.write(seller, seller.field(s.appealTitle.replaceAll('*', '')), 'short');
    await desk.tap(seller, s.appealSend);
    expect(seller.text(s.appealSend), findsWidgets, reason: 'too short to be sent');
    await desk.write(seller, seller.field(s.appealTitle.replaceAll('*', '')), 'It is real silver, stamped 925 inside.');
    await desk.picture(seller, 'appeal');
    await desk.tap(seller, s.appealSend);
    await desk.sees(seller, s.appealStatus('submitted'));
    expect(seller.text(s.appealAction), findsNothing, reason: 'one appeal for each decision');
    await expectLater(reporter.api.listing(item), throwsA(isA<ApiException>()), reason: 'an appeal alone changes nothing');

    // The owner reads it, looks, and gives the listing back.
    await desk.open(owner, '/moderation');
    await desk.tap(owner, s.deskAppeals);
    await desk.tap(owner, 'Karima');
    await desk.sees(owner, 'stamped 925');
    await desk.picture(owner, 'appeal_detail');
    await desk.tap(owner, s.appealDecision('review'));
    await desk.tap(owner, s.confirmLabel);
    await desk.until(owner, () => owner.text(s.appealDecision('review')).evaluate().isEmpty, 'the appeal under review');
    await desk.tap(owner, s.appealDecision('accept'));
    await desk.write(owner, owner.field(s.answerToPerson), 'You are right, sorry.');
    await desk.picture(owner, 'appeal_answer');
    await desk.tap(owner, s.confirmLabel);
    await desk.finds(owner, s.appealStatus('accepted'));
    expect((await reporter.api.listing(item)).status.name, 'active');

    await desk.open(owner, '/moderation');
    await desk.tap(owner, s.deskLog);
    await desk.sees(owner, s.moderationAction('restore_listing'));
    await desk.sees(owner, s.moderationAction('remove_listing'));
    await desk.picture(owner, 'log');
    await desk.open(seller, '/notifications');
    await desk.push(seller, '/settings/decisions');
    await desk.sees(seller, 'You are right, sorry.');
    await desk.picture(seller, 'answered');
    reporter.leave();
    await desk.close();
  });

  testWidgets('suspended: signed out, told why, contests from the login page, comes back',
      skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 4)), (tester) async {
    photos();
    final person = LivePhone('Nabil', server);
    final owner = LivePhone('Owner', server);
    final reporter = await Neighbour.join(server, 'Reporter');
    final desk = Desk(tester, [person, owner]);
    final s = owner.s;
    await desk.show();
    await desk.join(person);
    await desk.join(owner);
    await appoint(desk, owner);
    final item = await person.sells('Phone, pay first');
    final report = await reporter.api.report(target: 'listing', reason: 'suspicious_seller', listingId: item);

    await desk.push(owner, '/moderation/${report.id}');
    await desk.tap(owner, s.moderationAction('suspend'));
    await desk.sees(owner, s.ruleText('fraud'));
    await desk.tap(owner, s.confirmLabel);
    await desk.finds(owner, s.historyLabel);
    await expectLater(reporter.api.listing(item), throwsA(isA<ApiException>()));

    // The phone is signed out by itself.
    await desk.until(person, () => person.location == '/welcome' || person.location == '/login', 'the sign-in page', seconds: 15);
    await desk.picture(person, 'signed_out');
    if (person.location == '/welcome') await desk.push(person, '/login');
    final fields = person.within(find.byType(EditableText));
    await desk.write(person, fields.first, person.email);
    await desk.write(person, fields.last, password);
    await desk.tap(person, s.logInWithEmail);
    await desk.sees(person, 'suspended until');
    await desk.sees(person, s.ruleText('fraud'));
    await desk.picture(person, 'suspended');
    await desk.tap(person, s.appealAction);
    await desk.write(person, person.field(s.appealTitle.replaceAll('*', '')), 'My account was used by my cousin.');
    await desk.tap(person, s.appealSend);
    await desk.sees(person, s.appealSentBody);
    await desk.picture(person, 'suspended_appeal_sent');
    await desk.tap(person, s.close);
    await desk.tap(person, s.logInWithEmail);
    await desk.sees(person, s.appealStatus('submitted'));
    await desk.tap(person, s.close);

    final appeal = (await owner.backend.api.appeals(status: 'submitted')).items.single.appeal.id;
    await desk.open(owner, '/moderation');
    await desk.push(owner, '/moderation/appeals/$appeal');
    await desk.tap(owner, s.appealDecision('accept'));
    await desk.tap(owner, s.confirmLabel);
    await desk.finds(owner, s.appealStatus('accepted'));
    await desk.tap(person, s.logInWithEmail);
    await desk.isAt(person, '/home');
    expect((await reporter.api.listing(item)).title, 'Phone, pay first');
    reporter.leave();
    await desk.close();
  });

  testWidgets('a moderator has no owner actions, everybody else has nothing',
      skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    photos();
    final helper = LivePhone('Moderator', server);
    final other = LivePhone('Lina', server);
    final bad = await Neighbour.join(server, 'Bad');
    final desk = Desk(tester, [helper, other]);
    final s = helper.s;
    await desk.show();
    await desk.join(helper);
    await desk.join(other);
    await appoint(desk, helper);
    final item = await bad.sells('Copied bag');
    final report = await other.backend.api.report(target: 'listing', reason: 'prohibited', listingId: item);

    await desk.open(helper, '/moderation');
    await desk.sees(helper, s.deskOutstanding);
    await desk.finds(helper, s.deskReports);
    expect(helper.text(s.deskAppeals), findsNothing);
    expect(helper.text(s.deskLog), findsNothing);
    await desk.push(helper, '/moderation/${report.id}');
    await desk.finds(helper, s.moderationAction('restrict'));
    expect(helper.text(s.moderationAction('suspend')), findsNothing);
    expect(helper.text(s.moderationAction('disable')), findsNothing);
    final api = helper.backend.api;
    for (final action in ['suspend', 'disable']) {
      await expectLater(api.decide(report.id, action: action, days: action == 'suspend' ? 7 : null), throwsA(isA<ApiException>()), reason: action);
    }
    await expectLater(api.appeals(status: 'submitted'), throwsA(isA<ApiException>()));
    await expectLater(api.moderationLog(), throwsA(isA<ApiException>()));

    // Written by hand in the address: nothing either.
    await desk.push(other, '/moderation');
    await desk.sees(other, s.reportGone);
    await desk.picture(other, 'nothing_for_others');
    for (final call in [
      other.backend.api.moderationOverview,
      other.backend.api.moderationReports,
      other.backend.api.moderationLog,
      () => other.backend.api.decide(report.id, action: 'dismiss'),
    ]) {
      await expectLater(call(), refused('not_found'));
    }
    bad.leave();
    await desk.close();
  });

  for (final language in [AppLanguage.fr, AppLanguage.ar]) {
    testWidgets('the desk and the decisions, ${language.name}', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
      photos();
      final owner = LivePhone('Owner', server, language: language, dark: language == AppLanguage.ar);
      final person = await Neighbour.join(server, 'Person');
      final desk = Desk(tester, [owner]);
      final s = owner.s;
      await desk.show();
      await desk.join(owner);
      await appoint(desk, owner);
      final mine = await person.sells('Vase bleu');
      final item = await owner.sells('Lampe');
      final report = await owner.backend.api.report(target: 'listing', reason: 'spam_duplicate', listingId: mine);
      await person.api.report(target: 'listing', reason: 'misleading', listingId: item);
      await owner.backend.api.decide(report.id, action: 'remove_listing', reason: 'spam', note: 'Double');
      final decision = (await person.api.decisionsAboutMe()).first;
      await person.api.appealDecision(decision.id, 'Ce n’est pas un doublon, regardez.');
      await desk.open(owner, '/moderation');
      await desk.sees(owner, s.deskOutstanding);
      await desk.picture(owner, 'desk_${language.name}');
      await desk.scrollThrough(owner, 'desk_${language.name}');
      for (final (page, sees) in [
        ('/moderation/reports', s.deskTotal),
        ('/moderation/log', s.moderationAction('remove_listing')),
        ('/moderation/appeals', 'Person'),
      ]) {
        await desk.push(owner, page);
        await desk.sees(owner, sees);
        await desk.picture(owner, '${page.split('/').last}_${language.name}');
        owner.back();
        await desk.wait(500);
      }
      await desk.push(owner, '/moderation/${report.id}');
      await desk.tap(owner, s.moderationAction('warn'));
      await desk.sees(owner, s.whatTheySee);
      await desk.picture(owner, 'decision_${language.name}');
      person.leave();
      await desk.close();
    });
  }
}
