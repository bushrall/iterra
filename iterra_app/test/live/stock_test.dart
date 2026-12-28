// Several units in one listing, from the sell form to Sold out and back,
// with running apps and the real backend. See live_phones.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/core/utils/formatters.dart';
import 'package:iterra/data/models/stock.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:iterra/features/profile/presentation/controllers/transactions_controller.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:iterra/shared/widgets/inputs/code_input.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  // Otherwise the language and theme of one test are saved for the next.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const limit = Timeout(Duration(minutes: 4));

  testWidgets('from the sell form to sold out, and back on sale', skip: backendPython.isEmpty, timeout: limit, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final amina = LivePhone('Amina', server);
    final yacine = LivePhone('Yacine', server);
    final desk = Desk(tester, [amina, yacine]);
    final s = amina.s;
    await desk.show();
    for (final p in [amina, yacine]) {
      await desk.join(p);
    }

    // The seller offers three units in one listing. Zero is refused.
    amina.gallery.willReturn([File('assets/images/products/awatch-1.jpg').absolute.path]);
    await desk.open(amina, '/sell');
    await desk.tap(amina, 'Clothing');
    await desk.isAt(amina, '/sell/form');
    await desk.tap(amina, 'Women’s wear');
    await desk.tap(amina, s.addPhoto);
    await desk.sees(amina, '1/8');
    await desk.write(amina, amina.field(s.title), 'Linen napkins');
    final typed = amina.within(find.byType(EditableText));
    await desk.write(amina, typed.last, '1000');
    await desk.finds(amina, 'one listing is enough');
    final quantity = typed.at(typed.evaluate().length - 2);
    expect(tester.widget<EditableText>(quantity).controller.text, '1');
    await desk.write(amina, quantity, '0');
    await desk.tap(amina, s.publish);
    expect(amina.location, '/sell/form');
    await desk.finds(amina, s.quantityBetween(1, 999));
    await desk.write(amina, quantity, '2');
    await desk.tapOn(amina, amina.button(s.increaseQuantity), 'one more');
    await desk.picture(amina, 'sell_quantity');
    await desk.tap(amina, s.publish);
    await desk.isAt(amina, '/sell/published');
    await desk.tap(amina, s.viewListing);
    await desk.finds(amina, s.unitsAvailable(3));
    final page = amina.location;
    final id = page.split('/').last;
    await desk.picture(amina, 'own_listing');
    ListingStock stockOn(LivePhone p) => p.read<ListingRepository>().byId(id).stock!;

    // The buyer sees what is left and asks for two, never for more than that.
    await desk.push(yacine, page);
    await desk.finds(yacine, s.fewLeft);
    await desk.picture(yacine, 'few_left');
    await desk.tap(yacine, s.chat);
    await desk.tap(yacine, s.requestReservation);
    await desk.sees(yacine, 'do you want');
    for (var i = 0; i < 4; i++) {
      await desk.tapOn(yacine, yacine.button(s.increaseQuantity), 'one more');
    }
    await desk.sees(yacine, Formatters.amount(3000));
    await desk.tapOn(yacine, yacine.button(s.decreaseQuantity), 'one less');
    await desk.sees(yacine, Formatters.amount(2000));
    await desk.picture(yacine, 'reserve_two');
    await desk.tap(yacine, s.requestReservation);
    await desk.sees(yacine, 'seller approval');
    await desk.sees(yacine, s.units(2));
    await desk.picture(yacine, 'requested_two');
    expect(stockOn(yacine).available, 3, reason: 'a request holds nothing');

    // The seller sees how many, and accepts.
    await desk.open(amina, '/reservation-requests');
    await desk.sees(amina, s.units(2));
    await desk.picture(amina, 'request_two');
    await desk.tap(amina, s.accept);
    await desk.until(amina, () => stockOn(amina).available == 1, 'one left');
    expect((stockOn(amina).reserved, stockOn(amina).total), (2, 3));
    await desk.until(yacine, () => stockOn(yacine).available == 1, 'one left');
    await desk.picture(yacine, 'confirmed_two');

    // The handover sells both; the listing stays on sale with the last one.
    // The number it got from the backend, the same on both phones.
    final chat = '/chat/${yacine.read<ConversationsController>().conversation(yacine.location.split('/').last).id}';
    await _handOver(desk, seller: amina, buyer: yacine, chat: chat);
    await desk.open(yacine, '/transactions');
    await desk.sees(yacine, '2 × Linen napkins');
    await desk.sees(yacine, Formatters.amount(2000));
    await desk.picture(yacine, 'transaction_two');
    await desk.push(yacine, page);
    await desk.finds(yacine, s.lastItem);
    await desk.picture(yacine, 'last_item');

    // The same buyer comes back for it: no sheet for a single unit.
    await desk.open(yacine, chat);
    await desk.sees(yacine, s.leaveReview);
    await desk.tap(yacine, s.requestReservation);
    await desk.sees(yacine, 'seller approval');
    await desk.open(amina, chat);
    await desk.tap(amina, s.accept);
    await desk.until(amina, () => amina.read<ConversationsController>().hasReservation(chat.split('/').last), 'the reservation');
    await _handOver(desk, seller: amina, buyer: yacine, chat: chat);

    // Sold out by itself: nothing can be asked any more.
    await desk.open(yacine, '/home');
    await desk.push(yacine, page);
    await desk.finds(yacine, s.soldOut);
    await desk.picture(yacine, 'sold_out');
    expect(yacine.text(s.makeOffer), findsNothing);
    await desk.open(yacine, chat);
    await desk.sees(yacine, 'sold out');
    expect(yacine.text(s.requestReservation), findsNothing);
    await desk.picture(yacine, 'sold_out_chat');

    // After both apps were closed and opened again, everything is the same.
    for (final p in [amina, yacine]) {
      await desk.restart(p);
      await desk.isAt(p, '/home');
      await desk.push(p, page);
      await desk.until(p, () => p.read<ListingRepository>().maybeById(id)?.stock?.sold == 3, 'three sold');
      expect((stockOn(p).available, stockOn(p).reserved, stockOn(p).level), (0, 0, StockLevel.soldOut));
    }

    // The seller adds two: on sale again, for both.
    await desk.picture(amina, 'own_sold_out');
    await desk.tap(amina, s.addStock);
    await desk.isAt(amina, '$page/stock');
    await desk.finds(amina, s.stockHistory);
    for (var i = 0; i < 2; i++) {
      await desk.tapOn(amina, amina.button(s.increaseQuantity), 'one more');
    }
    await desk.tap(amina, s.saveStock);
    await desk.until(amina, () => stockOn(amina).available == 2, 'two left');
    await desk.picture(amina, 'stock');
    await desk.scrollThrough(amina, 'stock');
    await desk.open(yacine, '/home');
    await desk.push(yacine, page);
    await desk.finds(yacine, s.unitsAvailable(2));
    await desk.open(amina, '/me');
    await desk.finds(amina, '${s.unitsAvailable(2)} · ${s.unitsSold(3)}');
    await desk.picture(amina, 'me');
    await desk.close();
  });

  testWidgets('two buyers, and a seller whose figures are old', skip: backendPython.isEmpty, timeout: limit, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final nadia = LivePhone('Nadia', server);
    final lina = LivePhone('Lina', server);
    final desk = Desk(tester, [nadia, lina]);
    final s = nadia.s;
    await desk.show();
    for (final p in [nadia, lina]) {
      await desk.join(p);
    }
    final karim = await Neighbour.join(server, 'Karim');
    addTearDown(karim.leave);
    final item = await nadia.sells('Clay bowls', price: 500, quantity: 4);
    final page = '/product/srv$item';
    ListingStock stockOn(LivePhone p) => p.read<ListingRepository>().byId('srv$item').stock!;

    // Both ask for three of the four.
    await desk.push(lina, page);
    await desk.tap(lina, s.chat);
    await desk.tap(lina, s.requestReservation);
    for (var i = 0; i < 2; i++) {
      await desk.tapOn(lina, lina.button(s.increaseQuantity), 'one more');
    }
    await desk.tap(lina, s.requestReservation);
    await desk.sees(lina, 'seller approval');
    final chat = (await karim.api.openConversation(item)).conversation.id;
    await karim.api.reserve(chat, quantity: 3);

    // The seller has the stock page open while she accepts one elsewhere.
    await desk.push(nadia, '$page/stock');
    await desk.finds(nadia, s.stockHistory);
    await desk.write(nadia, nadia.within(find.byType(EditableText)), '6');
    final requests = await nadia.backend.api.reservationRequests();
    expect([for (final r in requests) r.quantity], [3, 3]);
    final first = requests.firstWhere((r) => r.buyer!.displayName == 'Karim');
    await nadia.backend.api.answerReservation(first.id, accept: true);

    // The other one no longer fits: told so, and may ask for the last one.
    await desk.sees(lina, 'fewer units are left');
    await desk.picture(lina, 'not_enough');
    await desk.until(lina, () => stockOn(lina).available == 1, 'one left');

    // Her edit was made on old figures: refused, and shown again.
    await desk.tap(nadia, s.saveStock);
    await desk.finds(nadia, s.stockChanged(1));
    expect((stockOn(nadia).available, stockOn(nadia).reserved, stockOn(nadia).total), (1, 3, 4));
    await desk.picture(nadia, 'stock_changed');

    // Karim cancels: his three units are for sale again at once.
    await karim.api.cancelReservation(first.id);
    await desk.until(lina, () => stockOn(lina).available == 4, 'four left');
    await nadia.read<ListingRepository>().load('srv$item');
    await desk.until(nadia, () => stockOn(nadia).available == 4 && stockOn(nadia).reserved == 0, 'four left');
    await desk.close();
  });

  for (final language in [AppLanguage.fr, AppLanguage.ar]) {
    testWidgets('the quantity pages in ${language.name}, dark, on a small phone', skip: backendPython.isEmpty, timeout: limit, (tester) async {
      usePhotosOf(server);
      addTearDown(() => debugNetworkImageHttpClientProvider = null);
      final seller = LivePhone('Sofia${language.name}', server, language: language, dark: true);
      final buyer = LivePhone('Rayan${language.name}', server, language: language);
      final desk = Desk(tester, [seller, buyer], phoneSize: const Size(360, 700), textScale: 1.2);
      final s = seller.s;
      await desk.show();
      for (final p in [seller, buyer]) {
        await desk.join(p);
      }
      final item = await seller.sells('Tasses', price: 1200, quantity: 5);
      final page = '/product/srv$item';
      await desk.push(buyer, page);
      await desk.finds(buyer, s.unitsAvailable(5));
      await desk.picture(buyer, 'product');
      await desk.tap(buyer, s.chat);
      await desk.tap(buyer, s.requestReservation);
      await desk.tapOn(buyer, buyer.button(s.increaseQuantity), 'one more');
      await desk.picture(buyer, 'reserve');
      await desk.tap(buyer, s.requestReservation);
      await desk.sees(buyer, s.units(2));
      await desk.picture(buyer, 'requested');
      await desk.open(seller, '/reservation-requests');
      await desk.sees(seller, s.units(2));
      await desk.picture(seller, 'request');
      await desk.tap(seller, s.accept);
      await desk.until(seller, () => seller.read<ListingRepository>().byId('srv$item').available == 3, 'three left');
      await desk.push(seller, '$page/stock');
      await desk.finds(seller, s.stockHistory);
      await desk.scrollThrough(seller, 'stock');
      seller.read<SellController>().startDraft('clothing');
      await desk.open(seller, '/sell/form');
      await desk.finds(seller, s.quantityHint);
      await desk.picture(seller, 'sell');
      expect(tester.takeException(), isNull);
      await desk.close();
    });
  }
}

/// The seller's code, typed by the buyer.
Future<void> _handOver(Desk desk, {required LivePhone seller, required LivePhone buyer, required String chat}) async {
  final s = seller.s;
  final id = chat.split('/').last;
  await buyer.read<ConversationsController>().suggestMeetingAt(id, 'Grande Poste', DateTime.now().add(const Duration(hours: 5)));
  await desk.open(seller, chat);
  await desk.tap(seller, s.agree);
  await desk.tap(seller, s.startHandover);
  await desk.tap(seller, s.showMyCode);
  String? code() => RegExp(r'\b(\d{3}) (\d{3})\b').allMatches(seller.screen).map((m) => '${m[1]}${m[2]}').firstOrNull;
  await desk.until(seller, () => code() != null, 'the code');
  await desk.open(buyer, chat);
  await desk.tap(buyer, s.startHandover);
  await desk.picture(buyer, 'handover');
  await desk.tap(buyer, s.typeTheirCode);
  for (final digit in code()!.split('')) {
    await desk.tapOn(buyer, find.descendant(of: buyer.within(find.byType(NumericKeypad)), matching: find.text(digit)), 'the key $digit');
  }
  for (final p in [seller, buyer]) {
    await desk.isAt(p, '/handover/success');
  }
  await desk.until(buyer, () => buyer.read<TransactionsController>().all.isNotEmpty, 'the record');
}
