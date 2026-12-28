// The complete exchange between two people, each with their own running app,
// through the real backend code. See live_phones.dart for what is real.
//
//   cd iterra_app
//   flutter test test/live/two_people_test.dart \
//     --dart-define=BACKEND_PYTHON=/path/to/iterra_backend/.venv/bin/python

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/core/utils/formatters.dart';
import 'package:iterra/data/models/search_filters.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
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

  testWidgets('from registration to the reviews', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 4)), (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final amina = LivePhone('Amina', server);
    final yacine = LivePhone('Yacine', server);
    final desk = Desk(tester, [amina, yacine]);
    final s = amina.s;
    await desk.show();

    // 1. and 2. Both create an account.
    for (final p in [amina, yacine]) {
      await register(desk, p);
    }

    // 3. Amina publishes a listing with two photos.
    amina.gallery.willReturn([_photo('awatch-1'), _photo('awatch-2')]);
    await desk.open(amina, '/sell');
    await desk.tap(amina, 'Clothing');
    await desk.isAt(amina, '/sell/form');
    await desk.tap(amina, 'Women’s wear');
    await desk.tap(amina, s.addPhoto);
    await desk.sees(amina, '2/8');
    await desk.write(amina, amina.field(s.title), 'Wool coat, camel');
    await desk.write(amina, amina.field(s.description), 'Worn one winter.');
    await desk.write(amina, amina.within(find.byType(EditableText)).last, '6000');
    await desk.picture(amina, 'sell_form');
    await desk.tap(amina, s.publish);
    await desk.isAt(amina, '/sell/published');
    await desk.tap(amina, s.viewListing);
    await desk.finds(amina, 'Wool coat, camel');
    final listingPage = amina.location;
    await desk.picture(amina, 'own_listing');

    // The section went to the backend and comes back with the listing.
    await yacine.read<ListingRepository>().searchServer(const SearchFilters(categoryId: 'clothing', subcategoryId: 'women'));
    expect(yacine.read<ListingRepository>().search(const SearchFilters(categoryId: 'clothing', subcategoryId: 'women')), hasLength(1));
    expect(yacine.read<ListingRepository>().search(const SearchFilters(categoryId: 'clothing', subcategoryId: 'men')), isEmpty);

    // 4. Yacine finds it by searching.
    yacine.push('/search');
    await desk.wait(500);
    await desk.write(yacine, yacine.within(find.byType(EditableText)), 'camel');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await desk.tap(yacine, 'Wool coat, camel');
    await desk.isAt(yacine, listingPage);
    await desk.picture(yacine, 'product');

    // 5. He writes to her; she reads it and answers.
    await desk.tap(yacine, s.chat);
    await desk.write(yacine, yacine.within(find.byType(EditableText)), 'Is it still available?');
    await desk.tapOn(yacine, yacine.button(s.sendMessage), 'Send');
    await desk.sees(yacine, 'Is it still available?');
    await desk.open(amina, '/inbox');
    await desk.tap(amina, 'Wool coat, camel');
    await desk.sees(amina, 'Is it still available?');
    final chat = amina.location;
    await desk.write(amina, amina.within(find.byType(EditableText)), 'Yes, come and see it.');
    await desk.tapOn(amina, amina.button(s.sendMessage), 'Send');
    await desk.sees(yacine, 'Yes, come and see it.');
    await desk.sees(amina, s.messageRead);

    // 6. to 8. Offer, counteroffer, accepted: the same price on both sides.
    await desk.tap(yacine, s.makeOffer);
    await desk.tap(yacine, '−15%');
    await desk.tap(yacine, s.sendOffer);
    await desk.sees(amina, Formatters.amount(5100));
    await desk.picture(amina, 'offer');
    await desk.tap(amina, s.counter);
    await desk.sees(amina, s.counteroffer);
    for (var i = 0; i < 2; i++) {
      await desk.tapOn(amina, amina.button(s.decrease100), 'less');
    }
    await desk.picture(amina, 'counter');
    await desk.tap(amina, s.sendCounter);
    await desk.tap(yacine, s.accept);
    for (final p in [amina, yacine]) {
      final id = chat.split('/').last;
      await desk.until(p, () => p.read<ConversationsController>().agreedPrice(id) == 5200, 'the agreed price');
    }

    // 9. and 10. He asks to reserve; nothing is held until she accepts.
    await desk.tap(yacine, s.requestReservation);
    await desk.sees(yacine, 'seller approval');
    expect(yacine.read<ConversationsController>().hasReservation(chat.split('/').last), isFalse);
    await desk.sees(amina, 'wants to');
    await desk.picture(yacine, 'requested');
    await desk.picture(amina, 'request_received');
    await desk.tap(amina, s.accept);
    for (final p in [amina, yacine]) {
      await desk.until(p, () => p.read<ConversationsController>().hasReservation(chat.split('/').last), 'the reservation');
      await desk.picture(p, 'reserved');
    }

    // They agree on a place.
    await desk.tap(yacine, s.suggestMeetingSpot);
    await desk.write(yacine, yacine.field(s.meetingPlace), 'Grande Poste, main door');
    await desk.picture(yacine, 'meeting_sheet');
    await desk.tap(yacine, s.sendSuggestion);
    await desk.tap(amina, s.agree);

    // 11. and 12. The handover: her code, typed on his phone.
    await desk.tap(amina, s.startHandover);
    await desk.tap(amina, s.showMyCode);
    await desk.until(amina, () => _codeOn(amina) != null, 'the code');
    await desk.picture(amina, 'code');
    final code = _codeOn(amina)!;
    await desk.tap(yacine, s.startHandover);
    await desk.picture(yacine, 'handover');
    await desk.tap(yacine, s.typeTheirCode);
    for (final digit in code.split('')) {
      await desk.tapOn(yacine, find.descendant(of: yacine.within(find.byType(NumericKeypad)), matching: find.text(digit)), 'the key $digit');
    }
    for (final p in [amina, yacine]) {
      await desk.isAt(p, '/handover/success');
      await desk.picture(p, 'handover_done');
    }

    // 13. and 14. Both may review, and do.
    for (final (p, other) in [(amina, yacine), (yacine, amina)]) {
      await desk.tap(p, s.rate(other.owner));
      await desk.isAt(p, '/review');
      await desk.tapOn(p, p.button(s.starsLabel(5)), 'five stars');
      await desk.write(p, p.within(find.byType(EditableText)), 'On time and kind, says ${p.owner}.');
      await desk.picture(p, 'review');
      await desk.tap(p, s.publishReview);
      await desk.until(p, () => p.location != '/review', 'the end of the review');
    }
    for (final (p, other) in [(amina, yacine), (yacine, amina)]) {
      await desk.open(p, '/seller/me');
      await desk.finds(p, 'says ${other.owner}');
      await desk.picture(p, 'profile_with_review');
    }

    // 15. The notifications of both, and the history.
    for (final p in [amina, yacine]) {
      await desk.open(p, '/notifications');
      await desk.finds(p, 'Wool coat');
      await desk.picture(p, 'notifications');
      await desk.open(p, '/transactions');
      await desk.finds(p, 'Wool coat');
      await desk.picture(p, 'transactions');
    }
    await desk.close();
  });
}

String _photo(String name) => File('assets/images/products/$name.jpg').absolute.path;

/// The six digits shown on the code page.
String? _codeOn(LivePhone phone) {
  final shown = phone.screen.split(' | ').where(RegExp(r'^\d{3} \d{3}$').hasMatch);
  return shown.isEmpty ? null : shown.first.replaceAll(' ', '');
}

/// Creates the account of [p] through the pages and lands on Home.
Future<void> register(Desk desk, LivePhone p) async {
  final s = p.s;
  await desk.tap(p, s.continueWithEmail);
  await desk.write(p, p.field(s.displayName), p.owner);
  await desk.write(p, p.field(s.email), p.email);
  await desk.write(p, p.field(s.password), password);
  await desk.picture(p, 'register');
  await desk.tap(p, s.createAccount);
  await desk.tap(p, s.continueLabel);
  await desk.tap(p, s.buildMyFeed);
  await desk.isAt(p, '/home');
}
