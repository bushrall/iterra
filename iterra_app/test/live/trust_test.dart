// Reservation requests, changes to messages, the organised inbox, reports,
// moderation and blocking: every action on one phone, its effect on the
// other, through the real backend code.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/features/messages/domain/chat_texts.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'live_phones.dart';

void main() {
  late TestServer server;

  setUpAll(() async {
    if (backendPython.isEmpty) return;
    HttpOverrides.global = null;
    server = await TestServer.start();
  });
  /// Must be undone before the test ends.
  void photos() {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
  }

  tearDownAll(() async {
    if (backendPython.isNotEmpty) await server.stop();
  });

  Matcher refused(String code) => throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  Future<void> say(Desk desk, LivePhone p, String text) async {
    await desk.write(p, p.within(find.byType(EditableText)), text);
    await desk.tapOn(p, p.button(p.s.sendMessage), 'Send');
    await desk.sees(p, text);
  }

  testWidgets('requests: declined, withdrawn, accepted before others, run out', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)),
      (tester) async {
    photos();
    final phone = LivePhone('Selma', server);
    final buyer = LivePhone('Bachir', server);
    final rival = await Neighbour.join(server, 'Rival');
    final desk = Desk(tester, [phone, buyer]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    await desk.join(buyer);
    final item = await phone.sells('Oak table');
    final chat = (await buyer.backend.api.openConversation(item)).conversation.id;
    final theirs = (await rival.api.openConversation(item)).conversation.id;
    await desk.push(buyer, '/chat/c$chat');

    // Asked, then taken back by the buyer.
    await desk.tap(buyer, s.requestReservation);
    await desk.sees(buyer, 'seller approval');
    await desk.open(phone, '/inbox');
    await desk.sees(phone, s.requestsToAnswerCount(1));
    await desk.tap(buyer, s.withdrawRequest);
    await desk.tap(buyer, s.withdrawRequest);
    await desk.sees(buyer, s.requestCancelledBody);
    await desk.until(phone, () => phone.read<ConversationsController>().requestsToAnswer == 0, 'no more requests');

    // Asked again, and declined by the seller on the page of requests.
    await desk.tap(buyer, s.requestReservation);
    await desk.push(phone, '/reservation-requests');
    await desk.sees(phone, 'Oak table');
    await desk.sees(phone, 'Bachir');
    await desk.picture(phone, 'requests');
    await desk.tap(phone, s.decline);
    await desk.tap(phone, s.decline);
    await desk.sees(buyer, s.requestRejectedBody);
    expect((await rival.api.listing(item)).status.name, 'active', reason: 'nothing is held by a request');

    // Two people ask; accepting one declines the other and holds the item.
    await desk.tap(buyer, s.requestReservation);
    await rival.api.reserve(theirs);
    await desk.until(phone, () => phone.read<ConversationsController>().requestsToAnswer == 2, 'both requests');
    await desk.wait(500);
    final mine = (await phone.backend.api.reservationRequests()).firstWhere((r) => r.status == 'pending' && r.conversationId == chat).id;
    final other = (await phone.backend.api.reservationRequests()).firstWhere((r) => r.status == 'pending' && r.conversationId == theirs).id;
    await phone.backend.api.answerReservation(mine, accept: true);
    await expectLater(phone.backend.api.answerReservation(other, accept: true), throwsA(isA<ApiException>()), reason: 'one confirmed reservation per item');
    await desk.until(buyer, () => buyer.read<ConversationsController>().hasReservation('c$chat'), 'the confirmed reservation');
    await desk.until(phone, () => phone.read<ConversationsController>().requestsToAnswer == 0, 'no more requests');
    expect((await rival.api.listing(item)).status.name, 'reserved');
    await desk.sees(phone, s.confirmedReservations);
    await desk.picture(phone, 'requests_answered');
    await desk.open(buyer, '/saved');
    await desk.picture(buyer, 'saved_reservation');

    // Nobody came: after a day it is free again, on both phones.
    await server.skip(hours: 25);
    await desk.until(buyer, () => !buyer.read<ConversationsController>().hasReservation('c$chat'), 'the end of the reservation');
    expect((await rival.api.listing(item)).status.name, 'active');
    rival.leave();
    await desk.close();
  });

  testWidgets('messages: edited, deleted for me, deleted for everyone', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    photos();
    final one = LivePhone('Imene', server);
    final two = LivePhone('Walid', server);
    final desk = Desk(tester, [one, two]);
    final s = one.s;
    await desk.show();
    await desk.join(one);
    await desk.join(two);
    final item = await one.sells('Green vase');
    final chat = (await two.backend.api.openConversation(item)).conversation.id;
    await desk.push(two, '/chat/c$chat');
    await desk.push(one, '/chat/c$chat');
    await say(desk, two, 'Is it avialable');
    await say(desk, two, 'Second thought');
    await desk.sees(one, 'Second thought');

    // Edited: both see the new text and the mark.
    await desk.hold(two, two.text('Is it avialable'), 'the message');
    await desk.picture(two, 'message_options');
    await desk.tap(two, s.editMessage);
    await desk.write(two, two.within(find.byType(EditableText)), 'Is it available');
    await desk.tapOn(two, two.button(s.save), 'Save');
    for (final p in [one, two]) {
      await desk.sees(p, 'Is it available');
      await desk.sees(p, s.edited);
      expect(p.text('Is it avialable'), findsNothing);
      await desk.picture(p, 'edited');
    }

    // The other person cannot edit it, only hide it from themselves.
    await desk.hold(one, one.text('Second thought'), 'the message');
    expect(one.text(s.editMessage), findsNothing);
    expect(one.text(s.deleteForEveryone), findsNothing);
    await desk.tap(one, s.deleteForMe);
    await desk.tap(one, s.deleteLabel);
    await desk.until(one, () => one.text('Second thought').evaluate().isEmpty, 'the message gone');
    expect(two.text('Second thought'), findsWidgets);

    // Deleted for everyone: both see that something was there. (Opened again:
    // the live test binding loses the second long press on the same widget.)
    two.back();
    await desk.wait(500);
    await desk.push(two, '/chat/c$chat');
    await desk.sees(two, 'Is it available');
    await desk.hold(two, two.text('Is it available'), 'the message');
    await desk.tap(two, s.deleteForEveryone);
    await desk.tap(two, s.deleteLabel);
    for (final p in [one, two]) {
      await desk.sees(p, s.of(ChatTexts.messageDeleted));
      expect(p.text('Is it available'), findsNothing);
      await desk.picture(p, 'deleted');
    }

    // Nothing comes back with a new launch.
    await desk.restart(one);
    await desk.isAt(one, '/home');
    await desk.push(one, '/chat/c$chat');
    await desk.sees(one, s.of(ChatTexts.messageDeleted));
    expect(one.text('Second thought'), findsNothing);
    await desk.close();
  });

  testWidgets('a message that cannot leave says so, and is sent once later', skip: backendPython.isEmpty, (tester) async {
    photos();
    final other = await Neighbour.join(server, 'Fodil');
    final phone = LivePhone('Warda', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    final item = await other.sells('Desk fan');
    final chat = (await phone.backend.api.openConversation(item)).conversation.id;
    await desk.push(phone, '/chat/c$chat');
    phone.connection.cut = true;
    await desk.write(phone, phone.within(find.byType(EditableText)), 'From the metro');
    await desk.tapOn(phone, phone.button(s.sendMessage), 'Send');
    await desk.wait(1500);
    await desk.picture(phone, 'not_sent');
    phone.connection.cut = false;
    await desk.hold(phone, phone.text('From the metro'), 'the message');
    if (phone.text(s.sendAgain).evaluate().isNotEmpty) await desk.tap(phone, s.sendAgain);
    await desk.wait(1500);
    final sent = (await other.api.conversation(chat)).messages.where((m) => m.body == 'From the metro');
    expect(sent, hasLength(1));
    other.leave();
    await desk.close();
  });

  testWidgets('conversations: pinned, starred, deleted for me only', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    photos();
    final phone = LivePhone('Ines', server);
    final first = await Neighbour.join(server, 'Oldest');
    final second = await Neighbour.join(server, 'Newest');
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    final item = await phone.sells('Red kettle');
    final a = (await first.api.openConversation(item)).conversation.id;
    await first.api.sendText(a, 'I was first', clientId: 'first-0001');
    final b = (await second.api.openConversation(item)).conversation.id;
    await second.api.sendText(b, 'I came later', clientId: 'second-001');
    await desk.open(phone, '/inbox');
    await desk.sees(phone, 'I was first');
    await desk.sees(phone, 'I came later');
    double top(String t) => tester.getTopLeft(phone.containing(t).first).dy;
    expect(top('I came later'), lessThan(top('I was first')));

    await desk.hold(phone, phone.containing('I was first'), 'the conversation');
    await desk.picture(phone, 'conversation_options');
    await desk.tap(phone, s.pinConversation);
    await desk.until(phone, () => top('I was first') < top('I came later'), 'the pinned conversation on top');
    await desk.hold(phone, phone.containing('I came later'), 'the conversation');
    await desk.tap(phone, s.starConversation);
    await desk.picture(phone, 'inbox_pinned');

    // Kept with the account: a new launch shows the same.
    await desk.restart(phone);
    await desk.isAt(phone, '/home');
    await desk.open(phone, '/inbox');
    await desk.sees(phone, 'I was first');
    await desk.wait(600);
    expect(top('I was first'), lessThan(top('I came later')));
    await desk.tap(phone, s.tabFlagged);
    await desk.sees(phone, 'I came later');
    expect(phone.containing('I was first'), findsNothing);
    await desk.picture(phone, 'inbox_starred');

    // Deleted here, still there for the other person.
    await desk.hold(phone, phone.containing('I came later'), 'the conversation');
    await desk.tap(phone, s.deleteConversation);
    await desk.tap(phone, s.deleteLabel);
    await desk.until(phone, () => phone.containing('I came later').evaluate().isEmpty, 'the conversation gone');
    await desk.restart(phone);
    await desk.isAt(phone, '/home');
    await desk.open(phone, '/inbox');
    await desk.sees(phone, 'I was first');
    expect(phone.containing('I came later'), findsNothing);
    expect((await second.api.conversation(b)).messages.map((m) => m.body), contains('I came later'));

    // A new message opens it again, without the old ones.
    await second.api.sendText(b, 'Hello again', clientId: 'second-002');
    await desk.sees(phone, 'Hello again');
    await desk.tapOn(phone, phone.containing('Hello again'), 'the conversation');
    await desk.isAt(phone, '/chat/c$b');
    await desk.sees(phone, 'Hello again');
    expect(phone.containing('I came later'), findsNothing);
    first.leave();
    second.leave();
    await desk.close();
  });

  testWidgets('blocked: neither sees the other, until it is lifted', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    photos();
    final phone = LivePhone('Lydia', server);
    final other = LivePhone('Nadir', server);
    final desk = Desk(tester, [phone, other]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    await desk.join(other);
    final item = await other.sells('Loud radio');
    final hers = await phone.sells('Quiet lamp');
    final chat = (await phone.backend.api.openConversation(item)).conversation.id;
    await phone.backend.api.sendText(chat, 'Hello Nadir', clientId: 'hello-00001');
    await desk.push(phone, '/chat/c$chat');
    await desk.push(other, '/chat/c$chat');
    await desk.sees(other, 'Hello Nadir');

    await desk.tapOn(phone, phone.button(s.more), 'the options');
    await desk.tap(phone, s.block);
    await desk.picture(phone, 'block_question');
    await desk.tap(phone, s.block);
    await desk.until(phone, () => !phone.location.startsWith('/chat'), 'the end of the chat');
    await desk.open(phone, '/inbox');
    await desk.wait(600);
    expect(phone.containing('Hello Nadir'), findsNothing);
    await desk.until(phone, () => phone.read<ListingRepository>().all.every((l) => !l.title.matches('loud radio')), 'the listings gone');

    // The same for him, whatever his app tries.
    await expectLater(other.backend.api.conversation(chat), throwsA(isA<ApiException>()));
    await expectLater(other.backend.api.sendText(chat, 'Why?', clientId: 'why-000001'), throwsA(isA<ApiException>()));
    await expectLater(other.backend.api.listing(hers), throwsA(isA<ApiException>()));
    await expectLater(other.backend.api.openConversation(hers), throwsA(isA<ApiException>()));
    expect((await other.backend.api.listings()).items.map((l) => l.id), isNot(contains(hers)));
    await desk.wait(2000);
    await desk.picture(other, 'blocked_chat');

    // Lifted in the settings: visible again.
    await desk.open(phone, '/settings/blocked');
    await desk.sees(phone, 'Nadir');
    await desk.picture(phone, 'blocked_people');
    await desk.tap(phone, s.unblock);
    await desk.wait(800);
    expect((await other.backend.api.listing(hers)).id, hers);
    await desk.open(phone, '/inbox');
    await desk.sees(phone, 'Hello Nadir');
    await desk.close();
  });

  testWidgets('a report, a moderator who restricts, and what each one sees', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    photos();
    final phone = LivePhone('Rania', server);
    final boss = LivePhone('Owner', server);
    final seller = await Neighbour.join(server, 'Shady');
    final desk = Desk(tester, [phone, boss]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    await desk.join(boss);
    final item = await seller.sells('Gold watch, very cheap');

    // Nobody else reaches the moderators' pages.
    await expectLater(phone.backend.api.moderationReports(), refused('not_found'));
    await expectLater(boss.backend.api.moderationReports(), refused('not_found'), reason: 'the address is not confirmed yet');
    await server.verify(boss.email);
    await desk.restart(boss);
    await desk.isAt(boss, '/home');

    await desk.push(phone, '/product/srv$item');
    await desk.tapOn(phone, phone.within(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().trim().toLowerCase().startsWith(s.report.toLowerCase()))), 'Report');
    await desk.tap(phone, s.reportReasonName('misleading'));
    await desk.write(phone, phone.within(find.byType(EditableText)), 'This is plated, not gold.');
    await desk.picture(phone, 'report_sheet');
    await desk.tap(phone, s.sendReport);
    await desk.isAt(phone, '/report-sent');
    await desk.picture(phone, 'report_sent');
    expect((await seller.api.listing(item)).status.name, 'active', reason: 'a report alone changes nothing');

    await desk.open(boss, '/settings');
    await desk.tap(boss, s.moderation);
    await desk.sees(boss, s.deskTotal);
    await desk.tap(boss, s.deskReports);
    await desk.tap(boss, s.reportReasonName('misleading'));
    await desk.sees(boss, 'This is plated');
    await desk.picture(boss, 'moderation_report');
    await desk.tap(boss, s.moderationAction('restrict'));
    await desk.write(boss, boss.within(find.byType(EditableText)), 'Second time.');
    await desk.picture(boss, 'moderation_decision');
    await desk.tap(boss, s.confirmLabel);
    await desk.finds(boss, s.historyLabel);
    await expectLater(seller.sells('Another watch'), refused('account_restricted'));
    await desk.tap(boss, s.moderationAction('remove_listing'));
    await desk.tap(boss, s.confirmLabel);
    await desk.wait(500);
    await expectLater(phone.backend.api.listing(item), throwsA(isA<ApiException>()));

    // The reporter learns that it was handled, not how.
    await desk.open(phone, '/notifications');
    await desk.picture(phone, 'report_notification');
    final notes = await phone.backend.api.notifications();
    expect(notes.first.kind, 'report_updated');
    expect('${notes.first.params}', isNot(contains('restrict')));

    // Disabled: the account can no longer be used.
    await desk.tap(boss, s.moderationAction('disable'));
    await desk.tap(boss, s.confirmLabel);
    await desk.wait(500);
    await expectLater(seller.api.login('shady@example.test', password), refused('account_suspended'));
    seller.leave();
    await desk.close();
  });
}
