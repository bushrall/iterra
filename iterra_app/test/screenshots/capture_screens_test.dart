// Captures every screen and state of the running app, in light and dark.
//
//   flutter test test/screenshots --dart-define=CAPTURE_SCREENSHOTS=true
//
// Each capture boots the real `IterraApp` (real router, controllers, mock
// data, fonts and images), drives it to the screen like a user would
// (navigation, controller actions, opening sheets) and renders the widget
// tree to PNG at 390 × 844 logical pixels, 2× density. Files are written to
// screenshots/light/screen_XX.png and screenshots/dark/screen_XX.png, and an
// index is written to screenshots/INDEX.md.
//
// Without the define the test is skipped, so `flutter test` stays fast.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:iterra/app/app.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/utils/app_clock.dart';
import 'package:iterra/data/mock/mock_activity.dart';
import 'package:iterra/data/models/conversation.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/handover/presentation/controllers/handover_controller.dart';
import 'package:iterra/features/home/presentation/controllers/home_controller.dart';
import 'package:iterra/features/home/presentation/widgets/why_sheet.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:iterra/features/messages/presentation/widgets/deal_sheets.dart';
import 'package:iterra/features/product/presentation/widgets/offer_sheet.dart';
import 'package:iterra/features/product/presentation/widgets/report_sheet.dart';
import 'package:iterra/features/search/presentation/controllers/listing_search_controller.dart';
import 'package:iterra/features/search/presentation/widgets/filters_sheet.dart';
import 'package:iterra/features/search/presentation/widgets/sort_sheet.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../fakes/fake_listing_api_service.dart';
import '../helpers.dart' show testDatabase;

const _capture = bool.fromEnvironment('CAPTURE_SCREENSHOTS');
const _size = Size(390, 844);
const _ratio = 2.0;

typedef Setup = void Function(BuildContext context);

/// One capture: where to go and what to do first.
class Shot {
  const Shot(this.section, this.name, this.location,
      {this.setup, this.after, this.boot = false, this.push = true, this.wait = 1600, this.language = AppLanguage.en});

  final String section;
  final String name;
  final String location;

  /// Runs on the app's controllers before navigating.
  final Setup? setup;

  /// Runs on the destination screen (opens a sheet, taps a control…).
  final Setup? after;

  /// Start the app directly at [location] (onboarding screens).
  final bool boot;

  /// Push [location] above home (keeps the back button) instead of `go`.
  final bool push;

  /// Milliseconds to let the screen settle before the capture.
  final int wait;

  /// App language (Arabic switches the layout to right-to-left).
  final AppLanguage language;
}

T _read<T>(BuildContext c) => Provider.of<T>(c, listen: false);

final shots = <Shot>[
  // ── Onboarding ──
  const Shot('Onboarding', 'Welcome', Routes.welcome, boot: true),
  const Shot('Onboarding', 'Language choice', Routes.languagePick, boot: true),
  const Shot('Onboarding', 'Registration', Routes.register, boot: true),
  const Shot('Onboarding', 'Email code', Routes.verify, boot: true),
  const Shot('Onboarding', 'Preferences', Routes.preferences, boot: true),
  const Shot('Onboarding', 'Notification permission', Routes.notificationPermission, boot: true),
  const Shot('Onboarding', 'Log in · error', '${Routes.login}?error=1', boot: true, wait: 2200),
  // ── Home & discovery ──
  const Shot('Home & discovery', 'Home · For You', Routes.home, push: false, wait: 2200),
  Shot('Home & discovery', 'Home · loading', Routes.home, push: false, wait: 300, setup: (c) => _read<HomeController>(c).showSkeleton()),
  Shot('Home & discovery', 'Why these? (sheet)', Routes.home, push: false, wait: 2200, after: (c) => showWhySheet(c)),
  const Shot('Home & discovery', 'Categories', Routes.categories),
  Shot('Home & discovery', 'Editorial collection', Routes.collection('winter')),
  Shot('Home & discovery', 'Budget collection', Routes.collection('budget')),
  Shot('Home & discovery', 'Nearby', Routes.collection('near')),
  // ── Search ──
  const Shot('Search', 'Search', Routes.search),
  Shot('Search', 'Results · list', '${Routes.results}?layout=list', setup: (c) => _read<ListingSearchController>(c).browseCategory('clothing')),
  Shot('Search', 'Results · grid', Routes.results, setup: (c) => _read<ListingSearchController>(c).browseCategory('clothing')),
  Shot('Search', 'Filters (sheet)', Routes.results, after: (c) => showFiltersSheet(c)),
  Shot('Search', 'Sort (sheet)', Routes.results, after: (c) => showSortSheet(c)),
  Shot('Search', 'No results', Routes.results, setup: (c) => _read<ListingSearchController>(c).searchFor('gramophone')),
  // ── Product ──
  Shot('Product', 'Product detail', Routes.product('l01')),
  Shot('Product', 'Phone listing', Routes.product('l02')),
  Shot('Product', 'Gallery', Routes.gallery('l01')),
  Shot('Product', 'Make an offer (sheet)', Routes.product('l01'), after: (c) => showOfferSheet(c, _read<ListingRepository>(c).byId('l01'))),
  Shot('Product', 'Report listing (sheet)', Routes.product('l01'), after: (c) => showReportSheet(c)),
  Shot('Product', 'Reserved item', Routes.product('l05')),
  Shot('Product', 'Sold item', Routes.product('l18')),
  Shot('Product', 'Seller profile', Routes.seller('u1')),
  // ── Sell ──
  const Shot('Sell', 'Category', Routes.sell, push: false),
  Shot('Sell', 'Form · clothing', Routes.sellForm, setup: (c) => _read<SellController>(c).startDraft('clothing')),
  Shot('Sell', 'Form · phones', Routes.sellForm, setup: (c) => _read<SellController>(c).startDraft('phones')),
  Shot('Sell', 'Form · furniture', Routes.sellForm, setup: (c) => _read<SellController>(c).startDraft('home')),
  Shot('Sell', 'Form · generic', Routes.sellForm, setup: (c) => _read<SellController>(c).startDraft('other')),
  Shot('Sell', 'Duplicate photo', Routes.sellForm, wait: 2000, setup: (c) {
    _read<SellController>(c)
      ..startDraft('clothing')
      ..addPhoto()
      ..addPhoto();
  }),
  Shot('Sell', 'Uploading', Routes.sellUpload, wait: 700, setup: (c) {
    _read<SellController>(c)
      ..startDraft('clothing')
      ..addPhoto()
      ..setTitle('Linen shirt')
      ..setPrice('2500')
      ..publish(online: true);
  }),
  Shot('Sell', 'Upload pending · offline', Routes.sellUpload, setup: (c) {
    _read<AppSettingsController>(c).setOnline(false);
    _read<SellController>(c)
      ..startDraft('clothing')
      ..publish(online: false);
  }),
  Shot('Sell', 'Upload failed', Routes.sellUpload, setup: (c) {
    final sell = _read<SellController>(c);
    sell.showFailedUpload(sell.savedDrafts.first);
  }),
  // Publishes for real: the upload finishes and the app moves on to "Published".
  Shot('Sell', 'Published', Routes.sellUpload, wait: 6000, setup: (c) {
    _read<SellController>(c)
      ..startDraft('clothing')
      ..setTitle('Linen shirt, white')
      ..setPrice('2500')
      ..publish(online: true);
  }),
  // ── Messages & offers ──
  const Shot('Messages & offers', 'Inbox', Routes.inbox, push: false),
  Shot('Messages & offers', 'Negotiation', Routes.conversation('c1')),
  Shot('Messages & offers', 'Counteroffer (sheet)', Routes.conversation('c1'), after: (c) {
    final deals = _read<ConversationsController>(c);
    final offer = deals.messages('c1').whereType<OfferMessage>().last;
    final listing = _read<ListingRepository>(c).byId(deals.conversation('c1').listingId);
    showCounterSheet(c, conversationId: 'c1', replyingTo: offer, listing: listing);
  }),
  Shot('Messages & offers', 'Reserved + meeting', Routes.conversation('c2')),
  Shot('Messages & offers', 'Suggest meeting (sheet)', Routes.conversation('c2'), after: (c) => showMeetingSheet(c, conversationId: 'c2')),
  Shot('Messages & offers', 'Selling · incoming offer', Routes.conversation('c4')),
  Shot('Messages & offers', 'Expired offer', Routes.conversation('c5')),
  Shot('Messages & offers', 'Blocked user', Routes.conversation('c6')),
  // ── Verified handover ──
  Shot('Verified handover', 'Preparation', Routes.handover, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('Verified handover', 'Show QR + code', Routes.handoverShowCode, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('Verified handover', 'Scan', Routes.handoverScan, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('Verified handover', 'Manual code', Routes.handoverEnterCode, setup: (c) {
    final h = _read<HandoverController>(c)..start('l05');
    for (final d in '4829'.split('')) {
      h.press(d);
    }
  }),
  Shot('Verified handover', 'Invalid code', Routes.handoverEnterCode, setup: (c) {
    _read<HandoverController>(c)
      ..start('l05')
      ..showInvalid('481913');
  }),
  const Shot('Verified handover', 'Camera denied', Routes.handoverCameraDenied),
  Shot('Verified handover', 'Waiting for other', Routes.handoverWaiting, wait: 900, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('Verified handover', 'Confirmed', Routes.handoverSuccess, setup: (c) {
    _read<HandoverController>(c)
      ..start('l05')
      ..complete();
  }),
  Shot('Verified handover', 'Expired code', Routes.handoverExpired, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('Verified handover', 'Rate handover', Routes.review, setup: (c) => _read<HandoverController>(c).startReview(mockTransactions.firstWhere((t) => !t.rated))),
  // ── Saved & reservations ──
  const Shot('Saved & reservations', 'Favourites', Routes.saved, push: false),
  const Shot('Saved & reservations', 'Saved searches', '${Routes.saved}?tab=searches', push: false),
  const Shot('Saved & reservations', 'Reserved', '${Routes.saved}?tab=res', push: false),
  Shot('Saved & reservations', 'Reservation detail', Routes.reservation('l05')),
  Shot('Saved & reservations', 'Reservation expired', Routes.reservation(mockExpiredReservation.listingId)),
  // ── Profile & reputation ──
  const Shot('Profile & reputation', 'Dashboard', Routes.me, push: false),
  const Shot('Profile & reputation', 'Drafts', '${Routes.me}?tab=drafts', push: false),
  const Shot('Profile & reputation', 'Sold', '${Routes.me}?tab=sold', push: false),
  const Shot('Profile & reputation', 'Transactions', Routes.transactions),
  // ── Notifications & settings ──
  const Shot('Notifications & settings', 'Notifications', Routes.notifications),
  const Shot('Notifications & settings', 'Settings', Routes.settings),
  const Shot('Notifications & settings', 'Language', Routes.settingsLanguage),
  const Shot('Notifications & settings', 'Notification settings', Routes.settingsNotifications),
  Shot('Notifications & settings', 'Permission denied', Routes.settingsNotifications, setup: (c) => _read<AppSettingsController>(c).setNotificationsAllowed(false)),
  const Shot('Notifications & settings', 'Privacy', Routes.settingsPrivacy),
  const Shot('Notifications & settings', 'Blocked people', Routes.blocked),
  const Shot('Notifications & settings', 'Report sent', Routes.reportSent),
  // ── System states ──
  const Shot('System states', 'All states', Routes.states),
  const Shot('System states', 'Network error', Routes.networkError),
  Shot('System states', 'Offline home', Routes.home, push: false, wait: 2200, setup: (c) => _read<AppSettingsController>(c).setOnline(false)),
  const Shot('System states', 'Empty favourites', '${Routes.saved}?tab=fav&empty=1', push: false),
  // ── Languages (same screens in Arabic RTL and French) ──
  const Shot('Languages', 'Home · Arabic (RTL)', Routes.home, push: false, wait: 2200, language: AppLanguage.ar),
  Shot('Languages', 'Product · Arabic (RTL)', Routes.product('l01'), language: AppLanguage.ar),
  Shot('Languages', 'Negotiation · Arabic (RTL)', Routes.conversation('c1'), language: AppLanguage.ar),
  const Shot('Languages', 'Settings · French', Routes.settings, language: AppLanguage.fr),
];

void main() {
  // Pin the clock so dates, countdowns and the greeting are the same on every
  // run (Wednesday 3 December 2025, 16:00: the mock meeting is "Thu 04.12").
  setUpAll(() => AppClock.pin(DateTime(2025, 12, 3, 16)));
  tearDownAll(AppClock.reset);

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    group(mode, () {
      for (var i = 0; i < shots.length; i++) {
        final shot = shots[i];
        final no = (i + 1).toString().padLeft(2, '0');
        testWidgets('screen_$no ${shot.name}', skip: !_capture, (tester) async {
          await _captureShot(tester, shot, dark: dark, file: 'screenshots/$mode/screen_$no.png');
        });
      }
    });
  }

  test('write screenshots/INDEX.md', skip: !_capture, () {
    final b = StringBuffer()
      ..writeln('# Screenshot index')
      ..writeln()
      ..writeln('Captured from the running Flutter app by `test/screenshots/capture_screens_test.dart` '
          '(390 × 844 logical px at 2×). Same numbering in `light/` and `dark/`.')
      ..writeln()
      ..writeln('| # | Section | Screen | Route |')
      ..writeln('|---|---|---|---|');
    for (var i = 0; i < shots.length; i++) {
      final s = shots[i];
      b.writeln('| ${(i + 1).toString().padLeft(2, '0')} | ${s.section} | ${s.name} | `${s.location}` |');
    }
    File('screenshots/INDEX.md').writeAsStringSync(b.toString());
  });
}

Future<void> _captureShot(WidgetTester tester, Shot shot, {required bool dark, required String file}) async {
  tester.view.physicalSize = _size * _ratio;
  tester.view.devicePixelRatio = _ratio;
  tester.view.padding = const FakeViewPadding(top: 47 * _ratio, bottom: 34 * _ratio);
  tester.view.viewPadding = const FakeViewPadding(top: 47 * _ratio, bottom: 34 * _ratio);
  addTearDown(tester.view.reset);

  final settings = AppSettingsController(language: shot.language, themeMode: dark ? ThemeMode.dark : ThemeMode.light);
  final boundary = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(
    key: boundary,
    // The backend is an empty in-memory fake, so captures never use the network.
    child: IterraApp(initialLocation: shot.boot ? shot.location : Routes.home, settings: settings, listingApi: FakeListingApiService(), database: testDatabase(), simulatePhotos: true),
  ));
  await _pumpFor(tester, 400);

  BuildContext appContext() => tester.element(find.byType(Navigator).first);

  if (!shot.boot) {
    shot.setup?.call(appContext());
    await tester.pump();
    final router = GoRouter.of(appContext());
    if (shot.location != Routes.home || shot.setup == null) {
      if (shot.push) {
        router.push(shot.location);
      } else {
        router.go(shot.location);
      }
    }
  }
  await _pumpFor(tester, shot.after == null ? shot.wait : 900);
  if (shot.after != null) {
    shot.after!(tester.element(find.byType(Scaffold).last));
    await _pumpFor(tester, 700);
  }

  await _warmUpImages(tester);
  await tester.pump(const Duration(milliseconds: 16));

  final render = tester.renderObject<RenderRepaintBoundary>(find.byKey(boundary));
  final bytes = await tester.runAsync(() async {
    final ui.Image image = await render.toImage(pixelRatio: _ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  File(file)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!);

  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 10));
  settings.dispose();
}

Future<void> _pumpFor(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Decodes asset images and SVG icons for real (they load asynchronously,
/// outside the fake test clock), then rebuilds.
Future<void> _warmUpImages(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final widget = element.widget as Image;
        await precacheImage(widget.image, element);
      }
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump(const Duration(milliseconds: 50));
  }
}
