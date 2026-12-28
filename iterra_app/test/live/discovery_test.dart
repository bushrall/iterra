// "Picked for you" and similar items, with a running app and the real
// backend.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/models/search_filters.dart';
import 'package:iterra/data/models/variant.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/editorial/widgets/ed_buttons.dart';
import 'package:iterra/editorial/widgets/ed_products.dart';
import 'package:iterra/features/discovery/picks_controller.dart';
import 'package:iterra/features/discovery/taste_log.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:iterra/features/search/presentation/controllers/listing_search_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'live_phones.dart';

void main() {
  late TestServer server;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    if (backendPython.isEmpty) return;
    HttpOverrides.global = null;
    server = await TestServer.start();
  });
  tearDown(() async {
    if (backendPython.isNotEmpty) await server.stop();
  });

  const limit = Timeout(Duration(minutes: 4));

  /// Two sellers: 26 pieces of clothing and 6 laptops.
  Future<Map<String, String>> fill() async {
    final ids = <String, String>{};
    final (karim, meriem) = (await Neighbour.join(server, 'Karim'), await Neighbour.join(server, 'Meriem'));
    addTearDown(karim.leave);
    addTearDown(meriem.leave);
    for (var i = 0; i < 26; i++) {
      final who = i.isEven ? karim : meriem;
      ids['Shirt $i'] = 'srv${await who.sells('Shirt $i', price: 1000 + i * 100, wilaya: i % 3 == 0 ? 'oran' : 'setif')}';
    }
    for (var i = 0; i < 6; i++) {
      ids['Laptop $i'] = 'srv${await karim.sells('Laptop $i', price: 60000 + i * 1000, category: 'tech', section: 'laptops')}';
    }
    return ids;
  }

  testWidgets('the arrow opens the page: reasons, more pages, answers, clearing', skip: backendPython.isEmpty, timeout: limit, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final ids = await fill();
    final lina = LivePhone('Lina', server);
    final desk = Desk(tester, [lina]);
    final s = lina.s;
    await desk.show();
    await desk.join(lina);
    final picks = lina.read<PicksController>();
    await desk.until(lina, () => picks.items.isNotEmpty, 'the first picks');
    expect(picks.personal, isFalse);
    await desk.tapOn(lina, lina.button('Picked for you'), 'the arrow of the section');
    await desk.isAt(lina, '/picked');
    await desk.sees(lina, s.pickedIntroNew);
    await desk.picture(lina, 'picked_new');

    // Down to the end: every page comes by itself, without repeats.
    await desk.until(lina, () {
      final page = tester.state<ScrollableState>(lina.within(find.byType(Scrollable)).first).position;
      page.jumpTo(page.maxScrollExtent);
      return !picks.hasMore;
    }, 'the last page', seconds: 25);
    final all = [for (final p in picks.items) p.listing.id];
    expect(all.toSet().length, all.length);
    expect(all.toSet(), ids.values.toSet());
    await desk.finds(lina, s.endOfPicks);
    await desk.picture(lina, 'picked_end');

    // What I look at counts: laptops come first after it.
    for (final n in ['Laptop 1', 'Laptop 2', 'Laptop 3']) {
      await desk.open(lina, '/home');
      await desk.push(lina, '/product/${ids[n]}');
      await desk.wait(300);
    }
    // Two are saved: that says more than looking.
    for (final n in ['Laptop 2', 'Laptop 3']) {
      await lina.backend.api.setFavourite(int.parse(ids[n]!.substring(3)), true);
    }
    lina.read<ListingSearchController>().setFilters(const SearchFilters(query: 'laptop', categoryId: 'tech'));
    await desk.wait(600);
    await desk.open(lina, '/home');
    await lina.read<TasteLog>().flush();
    expect(lina.connection.sent.where((r) => r == 'POST /me/activity'), isNotEmpty);
    await picks.load(fresh: true);
    await desk.wait(300);
    expect(picks.personal, isTrue);
    expect([for (final p in picks.items.take(3)) p.listing.categoryId], contains('tech'));
    await desk.open(lina, '/picked');
    await desk.picture(lina, 'picked_personal');

    // Not interested: gone at once and for good; undo gives it back.
    final first = picks.items.first.listing;
    Future<void> options() => desk.tapOn(
        lina, lina.within(find.byWidgetPredicate((w) => w is EdCircleButton && w.semanticLabel == '${s.optionsForItem}, ${first.title.en}')), 'the options');
    await options();
    await desk.sees(lina, s.moreLikeThis);
    await desk.picture(lina, 'answers');
    await desk.tap(lina, s.notInterested);
    await desk.sees(lina, s.feedbackThanks);
    expect(picks.items.map((p) => p.listing.id), isNot(contains(first.id)));
    await desk.tap(lina, s.undo);
    expect(picks.items.first.listing.id, first.id);
    await desk.wait(300);
    await options();
    await desk.tap(lina, s.notInterested);
    await desk.wait(500);
    await picks.load(fresh: true);
    expect(picks.items.map((p) => p.listing.id), isNot(contains(first.id)));

    // Clearing: the answers are forgotten; saved items still count.
    await desk.tap(lina, s.whyThese);
    await desk.sees(lina, s.forgetHistory);
    await desk.picture(lina, 'why');
    await desk.tap(lina, s.forgetHistory);
    await desk.wait(300);
    await desk.tapOn(lina, lina.text(s.forgetHistory).last, 'confirm');
    await desk.until(lina, () => picks.items.any((p) => p.listing.id == first.id), 'the refused item again');

    // No connection: said, with a way to try again.
    picks.clear();
    lina.connection.cut = true;
    await desk.open(lina, '/home');
    await desk.open(lina, '/picked');
    await desk.sees(lina, s.tryAgain);
    await desk.picture(lina, 'picked_error');
    lina.connection.cut = false;
    await desk.tap(lina, s.tryAgain);
    await desk.until(lina, () => picks.items.isNotEmpty, 'the picks again');
    expect(tester.takeException(), isNull);
    await desk.close();
  });

  testWidgets('interests go to the account, and to another phone', skip: backendPython.isEmpty, timeout: limit, (tester) async {
    await fill();
    final sami = LivePhone('Sami', server);
    final desk = Desk(tester, [sami]);
    await desk.show();
    await desk.join(sami);
    await desk.open(sami, '/onboarding/preferences');
    sami.read<SessionController>()
      ..toggleCategory('clothing')
      ..toggleCategory('phones')
      ..toggleCategory('tech');
    await desk.tap(sami, sami.s.buildMyFeed);
    await desk.until(sami, () => sami.read<SessionController>().categories.length == 1, 'one interest');
    await desk.wait(600);
    final interests = (await sami.backend.api.me()).json['interests'] as Map<String, dynamic>;
    expect(interests['categories'], ['tech']);
    final picks = sami.read<PicksController>();
    await picks.load(fresh: true);
    expect(picks.items.take(3).map((p) => p.listing.categoryId), contains('tech'));
    await desk.close();
  });

  testWidgets('similar items: closest first, the same size, all of them', skip: backendPython.isEmpty, timeout: limit, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    await fill();
    final karim = await Neighbour.join(server, 'Kamel');
    addTearDown(karim.leave);
    Future<String> tee(String title, String size, {String section = 'women'}) async =>
        'srv${await karim.sells(title, price: 1500, section: section, variants: [DraftVariant(size: size, color: 'Black', quantity: 2)])}';
    final m = await tee('Striped tee', 'M');
    final alsoM = await tee('Striped tee long', 'M');
    final onlyS = await tee('Striped tee short', 'S');
    final lina = LivePhone('Lina', server);
    final desk = Desk(tester, [lina]);
    final s = lina.s;
    await desk.show();
    await desk.join(lina);
    await desk.push(lina, '/product/$m');
    await desk.tapOn(lina, lina.button('Similar items'), 'the arrow');
    await desk.isAt(lina, '/product/$m/similar');
    await desk.sees(lina, s.similarClose);
    await desk.picture(lina, 'similar');
    Iterable<String> shown() => tester.widgetList<EdProductTile>(lina.within(find.byType(EdProductTile))).map((t) => t.listing.id);
    expect(shown().first, alsoM);
    final compared = await lina.read<ListingRepository>().loadSimilar(m, limit: 50);
    final order = [for (final i in compared.items) i.listingId];
    // Another size is a broader alternative, never among the closest.
    expect(compared.items.firstWhere((i) => i.listingId == onlyS).tier.isClose, isFalse);
    expect(order.last, isNot(onlyS), reason: 'still closer than a laptop');
    expect(shown(), isNot(contains(m)));
    await desk.scrollThrough(lina, 'similar');
    await desk.tap(lina, s.sameSizeOnly);
    await desk.wait(800);
    expect(shown(), [alsoM]);
    await desk.picture(lina, 'similar_same_size');
    expect(lina.read<ListingRepository>().maybeById(onlyS), isNotNull);
    expect(tester.takeException(), isNull);
    await desk.close();
  });

  testWidgets('a wilaya: alone, with other filters, and the same place on every page', skip: backendPython.isEmpty, timeout: limit, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final far = await Neighbour.join(server, 'Tahar');
    addTearDown(far.leave);
    final kettle = await far.sells('Copper kettle', wilaya: 'const', category: 'home', section: 'furniture');
    await far.sells('Wool scarf', wilaya: 'const');
    await far.sells('Steel kettle', wilaya: 'annaba', category: 'home', section: 'furniture');
    final p = LivePhone('Djamel', server);
    final desk = Desk(tester, [p]);
    final s = p.s;
    await desk.show();
    await desk.join(p);
    final search = p.read<ListingSearchController>();
    search.searchFor('kettle');
    await desk.push(p, '/results');
    Set<String> shown() => {for (final l in search.results) s.of(l.title)};
    await desk.until(p, () => shown().length == 2, 'both kettles');
    await desk.picture(p, 'results');
    await desk.tap(p, s.wilaya);
    await desk.write(p, p.field(s.searchWilayas), 'Constantine');
    await desk.tapOn(p, p.text('Constantine').last, 'Constantine');
    await desk.until(p, () => shown().length == 1, 'one kettle');
    expect(shown(), {'Copper kettle'});
    await desk.picture(p, 'results_wilaya');
    // The wilaya stays while the words and the category change.
    search.searchFor('');
    await desk.until(p, () => shown().length == 2, 'everything from Constantine');
    expect(shown(), {'Copper kettle', 'Wool scarf'});
    search.browseCategory('clothing');
    await desk.until(p, () => shown().length == 1, 'the clothes from Constantine');
    expect(shown(), {'Wool scarf'});
    await desk.push(p, '/product/srv$kettle');
    await desk.finds(p, 'Constantine');
    await desk.close();
  });

  for (final language in [AppLanguage.fr, AppLanguage.ar]) {
    testWidgets('the discovery pages in ${language.name}, dark, on a small phone', skip: backendPython.isEmpty, timeout: limit, (tester) async {
      usePhotosOf(server);
      addTearDown(() => debugNetworkImageHttpClientProvider = null);
      final ids = await fill();
      final p = LivePhone('Rayan${language.name}', server, language: language, dark: true);
      final desk = Desk(tester, [p], phoneSize: const Size(360, 700), textScale: 1.2);
      await desk.show();
      await desk.join(p);
      await desk.push(p, '/picked');
      await desk.until(p, () => p.read<PicksController>().items.isNotEmpty, 'the picks');
      await desk.picture(p, 'picked');
      await desk.scrollThrough(p, 'picked');
      await desk.push(p, '/product/${ids['Shirt 3']}/similar');
      await desk.wait(500);
      await desk.picture(p, 'similar');
      expect(tester.takeException(), isNull);
      await desk.close();
    });
  }
}
