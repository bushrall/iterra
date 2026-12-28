// Drafts that save themselves, sizes and colors with their own stock, and
// photos seen closely, with running apps and the real backend.

import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/models/listing.dart';
import 'package:iterra/data/models/variant.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/editorial/widgets/ed_layout.dart';
import 'package:iterra/editorial/widgets/ed_zoom.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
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
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const limit = Timeout(Duration(minutes: 4));

  Finder chip(LivePhone p, String label) => p.within(find.byWidgetPredicate((w) => w is EdChip && w.label == label));
  Listing listingOn(LivePhone p, String id) => p.read<ListingRepository>().byId(id);
  int left(LivePhone p, String id, String label) =>
      listingOn(p, id).variants.firstWhere((v) => v.choice.label.en == label).available;

  testWidgets('a draft saves itself, survives the app and another phone, then becomes a listing with sizes and colors',
      skip: backendPython.isEmpty, timeout: limit, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final amina = LivePhone('Amina', server);
    final desk = Desk(tester, [amina]);
    final s = amina.s;
    await desk.show();
    await desk.join(amina);
    amina.gallery.willReturn([File('assets/images/products/awatch-1.jpg').absolute.path]);
    await desk.open(amina, '/sell');
    await desk.tap(amina, 'Clothing');
    await desk.isAt(amina, '/sell/form');
    await desk.tap(amina, 'Women’s wear');
    await desk.tap(amina, s.addPhoto);
    await desk.sees(amina, '1/8');
    await desk.write(amina, amina.field(s.title), 'Cotton shirt');
    await desk.finds(amina, s.severalKinds(size: true, color: true));
    await desk.tap(amina, s.severalKinds(size: true, color: true));
    await desk.picture(amina, 'variants_empty');
    await desk.tapOn(amina, chip(amina, 'S').first, 'size S');
    await desk.tapOn(amina, chip(amina, 'M').first, 'size M');
    await desk.tapOn(amina, chip(amina, 'Black'), 'black');
    await desk.tapOn(amina, chip(amina, 'White'), 'white');
    await desk.finds(amina, s.unitsInAll(4));
    await desk.tapOn(amina, amina.button('${s.increaseQuantity}, M · Black'), 'one more M black');
    await desk.tapOn(amina, amina.button('${s.decreaseQuantity}, S · White'), 'no S white');
    await desk.finds(amina, s.unitsInAll(4));
    await desk.picture(amina, 'variants_filled');
    await desk.finds(amina, s.wilayaOnly);
    await desk.picture(amina, 'sell_wilaya');

    // The app is killed without a word: nothing is lost.
    await desk.wait(1500);
    await desk.restart(amina);
    await desk.isAt(amina, '/home');
    await desk.open(amina, '/me');
    await desk.tap(amina, s.tabDrafts);
    await desk.finds(amina, 'Cotton shirt');
    await desk.finds(amina, s.units(4));
    await desk.picture(amina, 'drafts');
    await desk.scrollThrough(amina, 'drafts');
    await desk.until(amina, () => amina.connection.sent.any((r) => r.startsWith('PUT /me/drafts/')), 'the draft on the account');

    // Nobody else sees it.
    final karim = await Neighbour.join(server, 'Karim');
    addTearDown(karim.leave);
    expect(await karim.api.drafts(), isEmpty);
    await karim.sells('Something else');

    // The same account on another phone: everything except the photo.
    final other = LivePhone('Amina', server);
    final second = Desk(tester, [other]);
    await tester.pumpWidget(const SizedBox());
    await second.show();
    await second.isAt(other, '/welcome');
    await second.open(other, '/login');
    await second.write(other, other.within(find.byType(EditableText)).first, other.email);
    await second.write(other, other.within(find.byType(EditableText)).last, password);
    await second.tapOn(other, other.text(s.logInWithEmail), 'log in');
    await second.isAt(other, '/home');
    await second.until(other, () => other.read<SellController>().savedDrafts.isNotEmpty, 'the draft');
    await second.open(other, '/me');
    await second.tap(other, s.tabDrafts);
    await second.tap(other, 'Cotton shirt');
    await second.isAt(other, '/sell/form');
    await second.finds(other, s.photosElsewhere(1));
    await second.picture(other, 'photos_elsewhere');
    expect(other.read<SellController>().draft!.variants.map((v) => (v.size, v.color, v.quantity)), [('S', 'Black', 1), ('S', 'White', 0), ('M', 'Black', 2), ('M', 'White', 1)]);
    other.back();
    await second.isAt(other, '/me');
    await second.close();

    // Back on the first phone it is finished and published.
    await desk.restart(amina);
    await desk.isAt(amina, '/home');
    await desk.open(amina, '/me');
    await desk.tap(amina, s.tabDrafts);
    await desk.tap(amina, 'Cotton shirt');
    await desk.isAt(amina, '/sell/form');
    await desk.tap(amina, s.publish);
    expect(amina.location, '/sell/form', reason: 'no price yet');
    final typed = amina.within(find.byType(EditableText));
    await desk.write(amina, typed.last, '1500');
    await desk.tap(amina, s.publish);
    await desk.isAt(amina, '/sell/published');
    await desk.tap(amina, s.viewListing);
    await desk.finds(amina, s.chosenColor);
    final id = amina.location.split('/').last;
    expect(listingOn(amina, id).variants.map((v) => (v.choice.label.en, v.available)), [('S · Black', 1), ('M · Black', 2), ('M · White', 1)]);
    await desk.picture(amina, 'published_variants');
    await desk.until(amina, () => amina.connection.sent.any((r) => r.startsWith('DELETE /me/drafts/')), 'the draft deleted from the account');
    expect(await amina.backend.api.drafts(), isEmpty);
    await desk.close();
  });

  testWidgets('a buyer chooses among what is left, and only that one leaves the stock', skip: backendPython.isEmpty, timeout: limit, (tester) async {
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
    final id = 'srv${await nadia.sells('Striped tee', price: 900, variants: const [
          DraftVariant(size: 'S', color: 'Black', quantity: 1),
          DraftVariant(size: 'M', color: 'Black', quantity: 3),
          DraftVariant(size: 'M', color: 'White', quantity: 1),
        ])}';
    await desk.push(lina, '/product/$id');
    await desk.finds(lina, s.chosenColor);
    // S exists in black only: choosing it after white clears white.
    await desk.tapOn(lina, chip(lina, 'White'), 'white');
    await desk.tapOn(lina, chip(lina, 'S').first, 'size S');
    await desk.picture(lina, 'choose_s');
    expect(tester.widget<EdChip>(chip(lina, 'White')).selected, isFalse);
    await desk.tapOn(lina, chip(lina, 'M').first, 'size M');
    await desk.tapOn(lina, chip(lina, 'Black'), 'black');
    await desk.picture(lina, 'chosen');
    await desk.tap(lina, s.chat);
    await desk.tap(lina, s.requestReservation);
    await desk.sees(lina, s.unitsAvailable(3).split(' ').first);
    for (var i = 0; i < 4; i++) {
      await desk.tapOn(lina, lina.button(s.increaseQuantity), 'one more');
    }
    await desk.tapOn(lina, lina.button(s.decreaseQuantity), 'one less');
    await desk.picture(lina, 'reserve');
    await desk.tap(lina, s.requestReservation);
    await desk.sees(lina, 'seller approval');
    await desk.sees(lina, 'M · Black');
    await desk.picture(lina, 'requested');
    final chat = lina.location;

    await desk.open(nadia, '/reservation-requests');
    await desk.sees(nadia, 'Striped tee');
    await desk.finds(nadia, 'Black');
    await desk.picture(nadia, 'request');
    await desk.tap(nadia, s.accept);
    await desk.until(nadia, () => left(nadia, id, 'M · Black') == 1, 'one M black left');
    expect((left(nadia, id, 'S · Black'), left(nadia, id, 'M · White')), (1, 1));

    // The stock page: each one apart, and a new color.
    await desk.push(nadia, '/product/$id/stock');
    await desk.finds(nadia, 'M · White');
    await desk.tapOn(nadia, nadia.button('${s.decreaseQuantity}, M · White'), 'no white');
    await desk.tap(nadia, s.saveStock);
    await desk.until(nadia, () => left(nadia, id, 'M · White') == 0, 'white sold out');
    await desk.picture(nadia, 'stock');
    await desk.tap(nadia, s.addVariant);
    await desk.sees(nadia, s.chooseWhich);
    await desk.tapOn(nadia, chip(nadia, 'L').first, 'L');
    await desk.tapOn(nadia, chip(nadia, 'Red'), 'red');
    await desk.picture(nadia, 'add_variant');
    await desk.tap(nadia, s.add);
    await desk.until(nadia, () => listingOn(nadia, id).variants.length == 4, 'L red');
    await desk.scrollThrough(nadia, 'stock');

    // The buyer cannot choose white any more.
    await desk.open(lina, '/home');
    await desk.push(lina, '/product/$id');
    await desk.until(lina, () => listingOn(lina, id).variants.length == 4, 'the new color');
    await desk.finds(lina, s.chosenColor);
    final white = tester.widget<EdChip>(chip(lina, 'White'));
    expect((white.onTap, white.crossed), (null, true));
    await desk.picture(lina, 'white_gone');

    // The reservation is cancelled: M black is back, nothing else moves.
    await lina.backend.api.cancelReservation((await lina.backend.api.myReservations()).first.id);
    await desk.until(lina, () => left(lina, id, 'M · Black') == 3, 'three M black');
    expect(left(lina, id, 'S · Black'), 1);
    await desk.push(lina, chat);
    await desk.picture(lina, 'chat');
    expect(tester.takeException(), isNull);
    await desk.close();
  });

  testWidgets('photos: zoom, move, turn the page, close; a profile picture opens larger', skip: backendPython.isEmpty, timeout: limit, (tester) async {
    usePhotosOf(server);
    addTearDown(() => debugNetworkImageHttpClientProvider = null);
    final sara = LivePhone('Sara', server);
    final desk = Desk(tester, [sara]);
    final s = sara.s;
    await desk.show();
    await desk.join(sara);
    sara.gallery.willReturn([for (final n in ['awatch-1', 'awatch-2']) File('assets/images/products/$n.jpg').absolute.path]);
    sara.read<SellController>().startDraft('clothing');
    await desk.open(sara, '/sell/form');
    await desk.tap(sara, 'Women’s wear');
    await desk.tap(sara, s.addPhoto);
    await desk.sees(sara, '2/8');
    await desk.write(sara, sara.field(s.title), 'Two photos');
    await desk.write(sara, sara.within(find.byType(EditableText)).last, '1500');
    await desk.tap(sara, s.publish);
    await desk.isAt(sara, '/sell/published');
    await desk.tap(sara, s.viewListing);
    await desk.wait(300);
    final page = sara.location;
    await desk.push(sara, '$page/gallery');
    await desk.sees(sara, '01 / 02');

    double scale() => tester.widget<InteractiveViewer>(sara.within(find.byType(InteractiveViewer)).first).transformationController!.value.getMaxScaleOnAxis();
    final middle = tester.getCenter(sara.within(find.byType(EdZoomable)).first);
    // Two fingers spreading sideways: it zooms and stays on this photo.
    final one = await tester.startGesture(middle - const Offset(20, 0), pointer: 7);
    final two = await tester.startGesture(middle + const Offset(20, 0), pointer: 8);
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await one.moveBy(const Offset(-10, 0));
      await two.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await one.up();
    await two.up();
    await desk.wait(400);
    expect(scale(), greaterThan(2));
    await desk.sees(sara, '01 / 02');
    await desk.picture(sara, 'zoomed');
    // While zoomed, one finger moves the photo: no other page, no closing.
    await tester.fling(sara.within(find.byType(EdZoomable)).first, const Offset(-200, 0), 1200);
    await desk.wait(500);
    await tester.fling(sara.within(find.byType(EdZoomable)).first, const Offset(0, 300), 1200);
    await desk.wait(500);
    await desk.isAt(sara, '$page/gallery');
    await desk.sees(sara, '01 / 02');
    // Two taps: back to normal, and in again.
    Future<void> twice() async {
      await tester.tapAt(middle);
      await tester.pump(kDoubleTapMinTime);
      await tester.tapAt(middle);
      await desk.wait(600);
    }

    await twice();
    expect(scale(), closeTo(1, .01));
    await twice();
    expect(scale(), closeTo(EdZoomable.doubleTapScale, .01));
    await twice();
    // At normal size: next page, then down to close.
    await tester.fling(sara.within(find.byType(EdZoomable)).first, const Offset(-250, 0), 1200);
    await desk.wait(600);
    await desk.sees(sara, '02 / 02');
    await tester.fling(sara.within(find.byType(EdZoomable)).first, const Offset(0, 300), 1200);
    await desk.isAt(sara, page);

    // No picture: nothing opens. With one: over the page, closed by a tap.
    await desk.open(sara, '/me');
    expect(sara.button(s.profilePhotoOf('Sara')), findsNothing);
    sara.gallery.willReturn([File('assets/images/products/awatch-1.jpg').absolute.path]);
    await desk.push(sara, '/settings/profile');
    await desk.tap(sara, s.changePhoto);
    await desk.wait(1500);
    await desk.tap(sara, s.saveChanges);
    await desk.wait(800);
    await desk.open(sara, '/me');
    await desk.tapOn(sara, sara.button(s.profilePhotoOf('Sara')), 'the profile picture');
    await desk.wait(800);
    await desk.picture(sara, 'avatar');
    expect(find.byType(EdZoomable), findsOneWidget);
    expect(sara.location, '/me');
    await tester.tapAt(const Offset(195, 575));
    await desk.wait(1300);
    expect(find.byType(EdZoomable), findsNothing);
    expect(sara.location, '/me');
    await desk.close();
  });

  for (final language in [AppLanguage.fr, AppLanguage.ar]) {
    testWidgets('sizes and colors in ${language.name}, dark, on a small phone', skip: backendPython.isEmpty, timeout: limit, (tester) async {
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
      final id = await seller.sells('Pull', price: 1200, variants: const [
        DraftVariant(size: 'S', color: 'Black', quantity: 2),
        DraftVariant(size: 'M', color: 'Beige', quantity: 4),
      ]);
      await desk.push(buyer, '/product/srv$id');
      await desk.finds(buyer, s.chosenColor);
      await desk.picture(buyer, 'product');
      await desk.tap(buyer, s.chat);
      await desk.tap(buyer, s.requestReservation);
      await desk.tapOn(buyer, chip(buyer, 'M').first, 'M');
      await desk.tapOn(buyer, chip(buyer, language == AppLanguage.fr ? 'Beige' : 'بيج'), 'off white');
      await desk.picture(buyer, 'reserve');
      await desk.tap(buyer, s.requestReservation);
      await desk.sees(buyer, 'M · ');
      await desk.picture(buyer, 'requested');
      await desk.push(seller, '/product/srv$id/stock');
      await desk.finds(seller, s.addVariant);
      await desk.picture(seller, 'stock');
      seller.read<SellController>().startDraft('clothing');
      await desk.open(seller, '/sell/form');
      await desk.tapOn(seller, seller.containing(language == AppLanguage.fr ? 'Femme' : 'ملابس نسائية'), 'the section');
      await desk.finds(seller, s.severalKinds(size: true, color: true));
      await desk.tap(seller, s.severalKinds(size: true, color: true));
      await desk.tapOn(seller, chip(seller, 'M'), 'M');
      await desk.tapOn(seller, chip(seller, language == AppLanguage.fr ? 'Beige' : 'بيج'), 'beige');
      await desk.finds(seller, s.unitsInAll(1));
      await desk.picture(seller, 'sell');
      expect(tester.takeException(), isNull);
      await desk.close();
    });
  }
}
