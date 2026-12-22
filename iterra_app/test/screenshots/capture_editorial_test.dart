// Captures the editorial redesign's screens in light and dark.
//
//   flutter test test/screenshots/capture_editorial_test.dart --dart-define=CAPTURE_EDITORIAL=true
//
// Same approach as capture_screens_test.dart (real app, real router and
// controllers, in-memory backend and database), with the editorial design
// switched on. Each screen is captured at 390 × 844 and, for long pages,
// also as one tall image of the whole scroll (390 × [Shot.tall]).
// Files: screenshots/editorial/{light,dark}/NN_name.png.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:iterra/app/app.dart';
import 'package:iterra/app/routes/route_names.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/data/mock/mock_activity.dart';
import 'package:iterra/features/handover/presentation/controllers/handover_controller.dart';
import 'package:iterra/features/search/presentation/controllers/listing_search_controller.dart';
import 'package:iterra/features/search/presentation/widgets/filters_sheet.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../fakes/fake_listing_api_service.dart';
import '../helpers.dart' show testDatabase;

const _capture = bool.fromEnvironment('CAPTURE_EDITORIAL');
const _only = String.fromEnvironment('ONLY');
const _ratio = 2.0;

typedef Setup = void Function(BuildContext context);

class Shot {
  const Shot(this.name, this.location, {this.setup, this.after, this.boot = false, this.push = true, this.tall, this.language = AppLanguage.en});
  final String name;
  final String location;
  final Setup? setup;
  final Setup? after;
  final bool boot;
  final bool push;

  /// Height of the tall capture (whole page), if any.
  final double? tall;
  final AppLanguage language;
}

T _read<T>(BuildContext c) => Provider.of<T>(c, listen: false);

final shots = <Shot>[
  const Shot('welcome', Routes.welcome, boot: true),
  const Shot('home', Routes.home, push: false, tall: 5600),
  const Shot('home_ar', Routes.home, push: false, language: AppLanguage.ar),
  const Shot('categories', Routes.categories),
  const Shot('search', Routes.search),
  Shot('results', Routes.results, tall: 2400, setup: (c) => _read<ListingSearchController>(c).browseCategory('clothing')),
  Shot('results_empty', Routes.results, setup: (c) => _read<ListingSearchController>(c).searchFor('gramophone')),
  Shot('filters', Routes.results, after: (c) => showFiltersSheet(c)),
  Shot('product', Routes.product('l01'), tall: 3400),
  Shot('product_phone', Routes.product('l02')),
  Shot('product_reserved', Routes.product('l05')),
  Shot('gallery', Routes.gallery('l01')),
  Shot('seller', Routes.seller('u1'), tall: 2600),
  const Shot('saved', Routes.saved, push: false, tall: 2000),
  const Shot('saved_searches', '${Routes.saved}?tab=searches', push: false),
  const Shot('saved_reservations', '${Routes.saved}?tab=res', push: false),
  const Shot('inbox', Routes.inbox, push: false),
  const Shot('me', Routes.me, push: false, tall: 1900),
  const Shot('me_drafts', '${Routes.me}?tab=drafts', push: false),
  const Shot('sell', Routes.sell, push: false, tall: 1500),
  Shot('sell_form', Routes.sellForm, tall: 2600, setup: (c) => _read<SellController>(c).startDraft('clothing')),
  const Shot('settings', Routes.settings),
  const Shot('collection', '/collection/winter'),
  const Shot('notifications', Routes.notifications),
  const Shot('transactions', Routes.transactions),
  const Shot('login', Routes.login, boot: true),
  const Shot('register', Routes.register, boot: true),
  // Screens that used to be the MVP screens re-themed, now full editorial pages.
  const Shot('verify', Routes.verify, boot: true),
  const Shot('language_pick', Routes.languagePick, boot: true),
  const Shot('preferences', Routes.preferences, boot: true),
  const Shot('notification_permission', Routes.notificationPermission, boot: true),
  const Shot('chat_offer', '/chat/c1'),
  const Shot('chat_reserved', '/chat/c2'),
  const Shot('chat_blocked', '/chat/c6'),
  const Shot('reservation', '/reservation/l05'),
  Shot('handover_prep', Routes.handover, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('handover_code', Routes.handoverShowCode, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('handover_scan', Routes.handoverScan, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('handover_enter', Routes.handoverEnterCode, setup: (c) => _read<HandoverController>(c).start('l05')),
  const Shot('handover_camera', Routes.handoverCameraDenied),
  Shot('handover_waiting', Routes.handoverWaiting, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('handover_success', Routes.handoverSuccess, setup: (c) => _read<HandoverController>(c)..start('l05')..complete()),
  Shot('handover_expired', Routes.handoverExpired, setup: (c) => _read<HandoverController>(c).start('l05')),
  Shot('review', Routes.review, setup: (c) => _read<HandoverController>(c).startReview(mockTransactions.firstWhere((t) => !t.rated))),
  const Shot('settings_language', Routes.settingsLanguage),
  const Shot('settings_notifications', Routes.settingsNotifications),
  const Shot('settings_privacy', Routes.settingsPrivacy),
  const Shot('blocked', Routes.blocked),
  const Shot('terms', Routes.terms, tall: 2200),
  const Shot('privacy', Routes.privacy),
  const Shot('report_sent', Routes.reportSent),
  const Shot('states', Routes.states),
  const Shot('network_error', Routes.networkError),
  Shot('upload', Routes.sellUpload, setup: (c) => _read<SellController>(c).startDraft('clothing')),
  const Shot('chat_ar', '/chat/c1', language: AppLanguage.ar),
  const Shot('settings_ar', Routes.settings, language: AppLanguage.ar),
  const Shot('legal_ar', Routes.terms, language: AppLanguage.ar),
];

void main() {
  for (final dark in [false, true]) {
    for (var i = 0; i < shots.length; i++) {
      final shot = shots[i];
      if (_only.isNotEmpty && !_only.split(',').contains(shot.name)) continue;
      final folder = dark ? 'dark' : 'light';
      final n = (i + 1).toString().padLeft(2, '0');
      testWidgets('editorial $folder $n ${shot.name}', (tester) async {
        await _captureShot(tester, shot, dark: dark, file: 'screenshots/editorial/$folder/${n}_${shot.name}.png');
        if (shot.tall != null) {
          await _captureShot(tester, shot, dark: dark, file: 'screenshots/editorial/$folder/${n}_${shot.name}_full.png', height: shot.tall!);
        }
      }, skip: !_capture);
    }
  }
}

Future<void> _pumpFor(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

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

Future<void> _captureShot(WidgetTester tester, Shot shot, {required bool dark, required String file, double height = 844}) async {
  final size = Size(390, height);
  tester.view.physicalSize = size * _ratio;
  tester.view.devicePixelRatio = _ratio;
  tester.view.padding = const FakeViewPadding(top: 47 * _ratio, bottom: 34 * _ratio);
  tester.view.viewPadding = const FakeViewPadding(top: 47 * _ratio, bottom: 34 * _ratio);
  addTearDown(tester.view.reset);

  final settings = AppSettingsController(language: shot.language, themeMode: dark ? ThemeMode.dark : ThemeMode.light, design: AppDesign.editorial);
  final boundary = GlobalKey();
  await tester.pumpWidget(RepaintBoundary(
    key: boundary,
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
  await _pumpFor(tester, shot.after == null ? 2200 : 900);
  if (shot.after != null) {
    shot.after!(tester.element(find.byType(Scaffold).last));
    await _pumpFor(tester, 900);
  }

  await _warmUpImages(tester);
  await _pumpFor(tester, 600);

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
