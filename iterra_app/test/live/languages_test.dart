// Opens every page of the live app in the three languages, in light and dark
// and on a small phone with large text, on data made by two people. A layout
// that overflows fails the test; CAPTURE_LIVE keeps the pictures.
// How to run it: see two_people_test.dart.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/features/handover/presentation/controllers/handover_controller.dart';
import 'package:iterra/features/saved/presentation/controllers/favorites_controller.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'live_phones.dart';

const _small = Size(320, 640);

void main() {
  late TestServer server;
  setUpAll(() async {
    if (backendPython.isEmpty) return;
    HttpOverrides.global = null;
    server = await TestServer.start(email: true);
  });
  tearDownAll(() async {
    if (backendPython.isNotEmpty) await server.stop();
  });

  for (final (language, dark, size, scale) in [
    (AppLanguage.en, false, _small, 1.3),
    (AppLanguage.fr, false, _small, 1.3),
    (AppLanguage.ar, false, const Size(390, 844), 1.0),
    (AppLanguage.ar, true, _small, 1.3),
  ]) {
    final name = '${language.name}${dark ? ' dark' : ''}${size == _small ? ' small' : ''}';
    testWidgets('every page: $name', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
      usePhotosOf(server);
      addTearDown(() => debugNetworkImageHttpClientProvider = null);
      final id = name.replaceAll(' ', '');
      const channel = MethodChannel('dz.iterra/notifications');
      final permission = switch (language) { AppLanguage.en => 'notAsked', AppLanguage.fr => 'denied', _ => 'granted' };
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => permission);
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      final other = await Neighbour.join(server, 'Ines$id');
      final phone = LivePhone('Rayan$id', server, language: language, dark: dark);
      final desk = Desk(tester, [phone], phoneSize: size, textScale: scale);
      await desk.show();

      Future<void> see(String page, [String? label]) async {
        phone.push(page);
        await desk.wait(900);
        await desk.picture(phone, label ?? page.substring(1).replaceAll(RegExp(r'[/?=]'), '_'));
        // Down to the end of the page: everything has been laid out once.
        await desk.scrollThrough(phone, label ?? page.substring(1).replaceAll(RegExp(r'[/?=]'), '_'));
        phone.back();
        await desk.wait(400);
      }

      await desk.isAt(phone, '/welcome');
      await desk.picture(phone, 'welcome');
      await see('/login');
      await see('/register');
      await see('/forgot-password');
      await see('/link-google');
      await desk.join(phone);
      await see('/verify');
      await see('/verify?new=1');
      await see('/me', 'me_unverified');
      await server.verify(phone.email);
      await server.verify('ines$id@example.test');
      await see('/picked');
      await see('/settings/decisions');
      await see('/onboarding/language');
      await see('/onboarding/preferences');
      await see('/onboarding/notifications');

      // Two items of hers, one of mine, and a deal at every stage.
      final chair = await other.sells('Oak chair, four of them, one repaired');
      final lamp = await other.sells('Brass lamp', price: 1234500);
      final sold = await other.sells('Garden table');
      final mine = await phone.sells('Mountain bicycle');
      final me = phone.backend.api;
      final deal = (await me.openConversation(chair)).conversation.id;
      await me.sendText(deal, 'Bonjour, is it still available? السلام عليكم', clientId: 'mine-$id-1');
      final offer = (await me.makeOffer(deal, 3000, clientId: 'mine-$id-2')).conversation.offers.last;
      final counter = (await other.api.counterOffer(offer.id, 3600, clientId: 'hers-$id-1')).conversation.offers.last;
      await me.answerOffer(counter.id, 'accept');
      final held = (await me.reserve(deal)).conversation.reservations.single.id;
      await other.api.answerReservation(held, accept: true);
      await other.api.suggestMeeting(held, place: 'Grande Poste', at: DateTime.now().add(const Duration(days: 2)));
      final waiting = (await other.api.openConversation(mine)).conversation.id;
      await other.api.makeOffer(waiting, 3300, clientId: 'hers-$id-2');
      await other.api.reserve(waiting);
      final gone = (await me.sendText(waiting, 'Deleted', clientId: 'mine-$id-3')).messages.last.id;
      await me.deleteMessage(gone, forEveryone: true);
      final asked = (await me.openConversation(lamp)).conversation.id;
      await me.reserve(asked);
      await me.organise(asked, pinned: true, flagged: true);
      final past = (await me.openConversation(sold)).conversation.id;
      final pastHold = (await me.reserve(past)).conversation.reservations.single.id;
      await other.api.answerReservation(pastHold, accept: true);
      final code = await other.api.issueHandoverCode(pastHold);
      await me.confirmHandover(pastHold, code.code);
      final record = (await other.api.myHandovers()).single.id;
      await other.api.review(record, rating: 4, comment: 'Très bien, à l’heure. شكرا');

      await desk.restart(phone);
      await desk.isAt(phone, '/home');
      await desk.wait(1500);
      phone.read<FavoritesController>().toggle('srv$lamp');
      for (final tab in ['/home', '/saved', '/saved?tab=res', '/sell', '/inbox', '/me']) {
        phone.go(tab);
        await desk.wait(900);
        await desk.picture(phone, tab.substring(1).replaceAll(RegExp(r'[/?=]'), '_'));
        await desk.scrollThrough(phone, tab.substring(1).replaceAll(RegExp(r'[/?=]'), '_'));
      }
      for (final page in ['/search', '/results', '/categories', '/product/srv$lamp', '/product/srv$mine', '/product/srv$mine/edit', '/seller/me', '/chat/c$deal', '/chat/c$waiting', '/chat/c$past', '/chat/c$asked', '/reservation-requests', '/reservation/srv$lamp', '/reservation/srv$chair', '/transactions', '/notifications', '/settings', '/settings/profile', '/settings/password', '/settings/delete-account', '/settings/language', '/settings/notifications', '/settings/privacy', '/settings/blocked', '/legal/terms', '/legal/privacy']) {
        await see(page);
      }
      phone.read<HandoverController>().start('srv$chair');
      await see('/handover');
      await see('/handover/code');
      await see('/handover/enter');
      phone.read<SellController>().startDraft('phones');
      phone.push('/sell/form');
      await desk.wait(600);
      await desk.scrollThrough(phone, 'sell_form');
      other.leave();
      await desk.close();
    });
  }
}
