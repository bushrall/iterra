// What goes wrong between two people, in the running app and against the
// real backend code: expiry, two buyers for one item, wrong codes, a lost
// connection and lost answers. How to run it: see two_people_test.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/models/conversation.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:iterra/shared/widgets/inputs/code_input.dart';
import 'package:material_ui/material_ui.dart';

import 'live_phones.dart';

void main() {
  late TestServer server;
  setUpAll(() async {
    if (backendPython.isEmpty) return;
    HttpOverrides.global = null;
    server = await TestServer.start();
  });
  tearDownAll(() async {
    if (backendPython.isNotEmpty) await server.stop();
  });

  Matcher refused(String code) => throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  testWidgets('an offer nobody answered in time cannot be accepted', skip: backendPython.isEmpty, (tester) async {
    final buyer = await Neighbour.join(server, 'Karim');
    final seller = LivePhone('Salma', server);
    final desk = Desk(tester, [seller]);
    final s = seller.s;
    await desk.show();
    await desk.join(seller);
    final item = await seller.sells('Reading lamp');
    final chat = (await buyer.api.openConversation(item)).conversation.id;
    await buyer.api.makeOffer(chat, 3500, clientId: 'offer-karim-1');
    await desk.push(seller, '/chat/c$chat');
    await desk.sees(seller, s.accept);

    // 49 hours later her page still shows the button for a moment.
    seller.connection.cut = true;
    await server.skip(hours: 49);
    seller.connection.cut = false;
    await desk.tap(seller, s.accept);
    await desk.sees(seller, 'No reply within 48 h');
    await desk.picture(seller, 'offer_expired');
    expect(seller.read<ConversationsController>().agreedPrice('c$chat'), isNull);
    buyer.leave();
    await desk.close();
  });

  testWidgets('one item, two buyers: only the first holds it, and it comes back', skip: backendPython.isEmpty, (tester) async {
    final seller = await Neighbour.join(server, 'Omar');
    final quick = await Neighbour.join(server, 'Hana');
    final phone = LivePhone('Bilal', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    final item = await seller.sells('Blue bicycle');
    await desk.push(phone, '/product/srv$item');
    await desk.tap(phone, s.chat);
    await desk.sees(phone, s.requestReservation);
    final deals = phone.read<ConversationsController>();

    final theirs = (await quick.api.openConversation(item)).conversation.id;
    var held = await quick.api.reserve(theirs);
    await expectLater(quick.api.reserve(theirs), completes, reason: 'asking twice changes nothing');
    final request = held.conversation.reservations.single.id;
    await expectLater(quick.api.answerReservation(request, accept: true), refused('seller_only'));
    held = await seller.api.answerReservation(request, accept: true);

    // The button may still be there on Bilal's phone: the server refuses.
    if (phone.text(s.requestReservation).hitTestable().evaluate().isNotEmpty) await desk.tap(phone, s.requestReservation);
    await desk.wait(800);
    expect(phone.containing('Held for you'), findsNothing);
    await desk.picture(phone, 'held_by_somebody_else');

    // Hana lets it go: now it is free for him.
    await quick.api.cancelReservation(held.conversation.reservations.single.id);
    await desk.tap(phone, s.requestReservation);
    final mine = phone.location.split('/').last;
    await desk.sees(phone, 'seller approval');
    await seller.api.answerReservation((await seller.api.reservationRequests()).firstWhere((r) => r.status == 'pending').id, accept: true);
    await desk.until(phone, () => deals.hasReservation(mine), 'the reservation');

    // He does not come: after a day it is on sale again by itself.
    await server.skip(hours: 25);
    await desk.until(phone, () => !deals.hasReservation(mine), 'the end of the reservation');
    await desk.picture(phone, 'reservation_expired');
    expect((await quick.api.listing(item)).status.name, 'active');
    seller.leave();
    quick.leave();
    await desk.close();
  });

  testWidgets('three wrong codes lock the code; a new one works, once', skip: backendPython.isEmpty, (tester) async {
    final seller = await Neighbour.join(server, 'Farid');
    final phone = LivePhone('Imane', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    final item = await seller.sells('Oak chair');
    await desk.push(phone, '/product/srv$item');
    await desk.tap(phone, s.chat);
    await desk.tap(phone, s.requestReservation);
    await desk.sees(phone, 'seller approval');
    await seller.api.answerReservation((await seller.api.reservationRequests()).single.id, accept: true);
    final deals = phone.read<ConversationsController>();
    await desk.until(phone, () => deals.hasReservation(phone.location.split('/').last), 'the reservation');
    final hers = (await seller.api.conversations()).single;
    final reservation = hers.reservations.single.id;
    final meeting = await seller.api.suggestMeeting(reservation, place: 'Town hall', at: DateTime.now().add(const Duration(days: 6)));
    await desk.tap(phone, s.agree);
    expect(meeting.conversation.meetings, hasLength(1));

    Future<void> type(String code) async {
      for (final digit in code.split('')) {
        await desk.tapOn(phone, find.descendant(of: phone.within(find.byType(NumericKeypad)), matching: find.text(digit)), 'the key $digit');
      }
      await desk.wait(500);
    }

    final first = await seller.api.issueHandoverCode(reservation);
    final wrong = first.code == '111111' ? '222222' : '111111';
    await desk.tap(phone, s.startHandover);
    await desk.tap(phone, s.typeTheirCode);
    for (var i = 0; i < 3; i++) {
      await type(wrong);
      await desk.picture(phone, 'wrong_code');
    }
    await expectLater(seller.api.confirmHandover(reservation, first.code), refused('own_code'));
    expect((await seller.api.conversations()).single.completedHandoverId, isNull);

    final second = await seller.api.issueHandoverCode(reservation);
    phone.go('/inbox');
    await desk.wait(500);
    await desk.push(phone, '/chat/c${hers.id}');
    await desk.tap(phone, s.startHandover);
    await desk.tap(phone, s.typeTheirCode);
    await type(second.code);
    await desk.isAt(phone, '/handover/success');
    expect(await seller.api.myHandovers(), hasLength(1));
    expect((await seller.api.listing(item)).status.name, 'sold');
    seller.leave();
    await desk.close();
  });

  testWidgets('a message written without a connection is sent once, later', skip: backendPython.isEmpty, (tester) async {
    final seller = await Neighbour.join(server, 'Tarek');
    final phone = LivePhone('Yasmine', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    final item = await seller.sells('Desk fan');
    await desk.push(phone, '/product/srv$item');
    await desk.tap(phone, s.chat);
    phone.connection.cut = true;
    await desk.write(phone, phone.within(find.byType(EditableText)), 'Does it still work?');
    await desk.tapOn(phone, phone.button(s.sendMessage), 'Send');
    await desk.sees(phone, s.notSent);
    await desk.picture(phone, 'not_sent');
    expect(await seller.api.conversations(), isEmpty);

    phone.connection.cut = false;
    await desk.tap(phone, s.notSent);
    await desk.until(phone, () => phone.containing(s.notSent).evaluate().isEmpty, 'the message leaving');
    final chat = (await seller.api.conversations()).single;
    final texts = (await seller.api.conversation(chat.id)).messages.where((m) => m.body == 'Does it still work?');
    expect(texts, hasLength(1));
    expect(phone.read<ConversationsController>().messages('c${chat.id}').whereType<TextMessage>(), hasLength(1));
    seller.leave();
    await desk.close();
  });

  testWidgets('publishing survives a cut connection and a lost answer, without a double', skip: backendPython.isEmpty, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final phone = LivePhone('Walid', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    phone.gallery.willReturn([File('assets/images/products/belt-1.jpg').absolute.path]);
    await desk.open(phone, '/sell');
    await desk.tap(phone, 'Clothing');
    await desk.tap(phone, 'Women’s wear');
    await desk.tap(phone, s.addPhoto);
    await desk.sees(phone, '1/8');
    await desk.write(phone, phone.field(s.title), 'Leather belt');
    await desk.write(phone, phone.within(find.byType(EditableText)).last, '1500');
    phone.connection.cut = true;
    await desk.tap(phone, s.publish);
    await desk.finds(phone, s.retryNow);
    await desk.picture(phone, 'upload_failed');

    // The app is closed and opened again: the item waits among the drafts.
    await desk.restart(phone);
    await desk.isAt(phone, '/home');
    await desk.open(phone, '/me');
    phone.go('/me?tab=drafts');
    await desk.finds(phone, 'Leather belt');
    await desk.picture(phone, 'draft_kept');
    await desk.tap(phone, 'Leather belt');
    await desk.isAt(phone, '/sell/upload');

    // This time the photo arrives, but the server's answer gets lost.
    await server.loseNextPhotoAnswer();
    await desk.tap(phone, s.retryNow);
    await desk.wait(1500);
    if (phone.location == '/sell/upload') await desk.tap(phone, s.retryNow);
    await desk.isAt(phone, '/sell/published');
    final mine = await phone.backend.api.myListings();
    expect(mine.map((l) => l.title), ['Leather belt']);
    expect(mine.single.imageRefs, hasLength(1));
    await desk.close();
  });
}
