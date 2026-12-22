import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/app/app.dart';
import 'package:iterra/data/local/app_database.dart';
import 'package:iterra/data/photos/photo_services.dart';
import 'package:iterra/data/remote/listing_api_service.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes/fake_listing_api_service.dart';

/// A phone-sized viewport (iPhone 12-class: 390 × 844 logical px).
const phoneSize = Size(390, 844);

/// A real SQLite database (through FFI, the same SQL as on the phone) kept
/// in memory, so each test starts from a freshly created one. The
/// no-isolate factory keeps every call inside the widget test's fake clock
/// (a database file would need real I/O to open, which never completes
/// there).
///
/// It is not closed: closing a connection the app used inside the fake
/// clock never completes once the test body has ended. An in-memory
/// database is a few kilobytes and goes away with the test process.
AppDatabase testDatabase({bool seedDemoDrafts = true}) =>
    AppDatabase(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath, seedDemoDrafts: seedDemoDrafts);

/// Boots the real app at [location] and lets the first frames settle.
/// The backend is an in-memory fake unless [listingApi] is given; the local
/// database is a fresh in-memory one unless [database] is given. Photos are
/// the simulated ones unless [photos] (fakes of the gallery, storage and
/// upload) are given.
Future<void> pumpIterra(
  WidgetTester tester, {
  required String location,
  AppSettingsController? settings,
  SessionController? session,
  ListingApiService? listingApi,
  AppDatabase? database,
  PhotoServices? photos,
  Size size = phoneSize,
  double pixelRatio = 2,
}) async {
  tester.view.physicalSize = size * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(IterraApp(initialLocation: location, settings: settings, session: session, listingApi: listingApi ?? FakeListingApiService(), database: database ?? testDatabase(), photos: photos, simulatePhotos: photos == null));
  await settle(tester);
}

/// Pumps a fixed amount of time (the app has looping shimmer animations, so
/// `pumpAndSettle` would never return).
Future<void> settle(WidgetTester tester, [Duration total = const Duration(milliseconds: 1600)]) async {
  const step = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

/// Unmounts the app so every controller cancels its timers.
Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 10));
}

/// Taps the widget showing [text], scrolling it into view first.
Future<void> tapText(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    await tester.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);
  }
  final f = find.text(text).first;
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await settle(tester);
}
