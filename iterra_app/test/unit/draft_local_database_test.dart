import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/localized_text.dart';
import 'package:iterra/data/local/app_database.dart';
import 'package:iterra/data/local/draft_local_data_source.dart';
import 'package:iterra/data/mock/mock_activity.dart';
import 'package:iterra/data/models/listing_draft.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/repositories/activity_repository.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/listings/logic/listing_cubit.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fakes/fake_listing_api_service.dart';

/// The local draft database, on a real SQLite file (sqflite's FFI build,
/// same SQL as on Android). "Restarting the app" closes the database and
/// opens the same file again with new controllers and repositories.
void main() {
  late Directory dir;
  late String path;
  final opened = <AppDatabase>[];

  AppDatabase open({bool seed = false}) {
    final db = AppDatabase(factory: databaseFactoryFfiNoIsolate, path: path, seedDemoDrafts: seed);
    opened.add(db);
    return db;
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('iterra_db_test');
    path = '${dir.path}/iterra.db';
  });

  tearDown(() async {
    for (final db in opened) {
      await db.close();
    }
    opened.clear();
    dir.deleteSync(recursive: true);
  });

  const pixel = SavedDraft(
    id: 'd100',
    title: LocalizedText.all('Pixel 7'),
    categoryId: 'phones',
    photoCount: 3,
    uploadFailed: false,
    description: 'Like new, with case',
    price: '42000',
    quantity: 3,
    condition: ItemCondition.likeNew,
    openToOffers: false,
    fieldValues: {'model': 'Pixel 7', 'notes': 'Écran intact, بدون خدوش'},
    chipValues: {'storage': 2},
  );

  void expectSameDraft(SavedDraft actual, SavedDraft expected) {
    expect(actual.id, expected.id);
    expect([actual.title.en, actual.title.fr, actual.title.ar], [expected.title.en, expected.title.fr, expected.title.ar]);
    expect(actual.categoryId, expected.categoryId);
    expect(actual.photoCount, expected.photoCount);
    expect(actual.uploadFailed, expected.uploadFailed);
    expect(actual.description, expected.description);
    expect(actual.price, expected.price);
    expect(actual.quantity, expected.quantity);
    expect(actual.condition, expected.condition);
    expect(actual.openToOffers, expected.openToOffers);
    expect(actual.fieldValues, expected.fieldValues);
    expect(actual.chipValues, expected.chipValues);
  }

  group('database initialisation', () {
    test('creates iterra.db with the drafts table at the current version', () async {
      final db = await open().database;
      expect(File(path).existsSync(), isTrue);
      expect(await db.getVersion(), AppDatabase.version);
      expect(AppDatabase.migrations, hasLength(AppDatabase.version));
      final columns = [for (final r in await db.rawQuery('PRAGMA table_info(drafts)')) r['name']];
      expect(columns, [
        'id', 'title_en', 'title_fr', 'title_ar', 'category_id', 'photo_count', 'upload_failed', 'description', //
        'price', 'item_condition', 'open_to_offers', 'field_values', 'chip_values', 'created_at', 'updated_at', 'quantity',
        'wilaya_id', 'variants', 'owner', 'synced_at',
      ]);
    });

    test('a new database holds the demo drafts once, newest first', () async {
      final drafts = await DraftLocalDataSource(open(seed: true)).getAll();
      expect(drafts.map((d) => d.id), ['d1', 'd2']);
      expectSameDraft(drafts.first, mockDrafts.first);

      // Deleting one is permanent: re-opening does not seed again.
      await DraftLocalDataSource(opened.last).delete('d1');
      await opened.last.close();
      expect((await DraftLocalDataSource(open(seed: true)).getAll()).map((d) => d.id), ['d2']);
    });

    test('without seeding the database starts empty', () async {
      expect(await DraftLocalDataSource(open()).count(), 0);
    });

    test('the schema rejects invalid rows', () async {
      final db = await open().database;
      final row = DraftLocalDataSource.toRow(pixel, createdAt: 1, updatedAt: 1);
      expect(() => db.insert('drafts', {...row, 'photo_count': -1}), throwsA(isA<DatabaseException>()));
      expect(() => db.insert('drafts', {...row}..remove('category_id')), throwsA(isA<DatabaseException>()));
    });
  });

  group('create, read, update, delete', () {
    test('a saved draft is read back with every field', () async {
      final store = DraftLocalDataSource(open());
      await store.save(pixel);
      expectSameDraft((await store.getById('d100'))!, pixel);
      expect(await store.getAll(), hasLength(1));
      expect(await store.getById('nope'), isNull);
    });

    test('saving the same id updates it in place and keeps its position', () async {
      final store = DraftLocalDataSource(open());
      await store.save(pixel);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await store.save(const SavedDraft(id: 'd200', title: LocalizedText.all('Desk'), categoryId: 'home', photoCount: 1, uploadFailed: false));
      expect((await store.getAll()).map((d) => d.id), ['d200', 'd100']);

      await store.save(SavedDraft(
        id: 'd100',
        title: const LocalizedText.all('Pixel 7 Pro'),
        categoryId: 'phones',
        photoCount: 2,
        uploadFailed: true,
        price: '39000',
        condition: ItemCondition.good,
        fieldValues: const {'model': 'Pixel 7 Pro'},
      ));
      final all = await store.getAll();
      expect(all.map((d) => d.id), ['d200', 'd100'], reason: 'an update does not move the draft');
      final updated = all.last;
      expect(updated.title.en, 'Pixel 7 Pro');
      expect(updated.price, '39000');
      expect(updated.photoCount, 2);
      expect(updated.uploadFailed, isTrue);
      expect(updated.condition, ItemCondition.good);
      expect(updated.fieldValues, {'model': 'Pixel 7 Pro'});
      expect(updated.chipValues, isEmpty);
    });

    test('delete removes the draft and reports whether it existed', () async {
      final store = DraftLocalDataSource(open());
      await store.save(pixel);
      expect(await store.delete('d100'), isTrue);
      expect(await store.delete('d100'), isFalse);
      expect(await store.count(), 0);
    });

    test('drafts survive closing and re-opening the database', () async {
      final first = open();
      await DraftLocalDataSource(first).save(pixel);
      await first.close();

      final again = DraftLocalDataSource(open());
      expectSameDraft((await again.getById('d100'))!, pixel);
    });
  });

  group('sell flow with the database (app restart = new controllers, same file)', () {
    // The simulated photo upload runs on real timers here (a few seconds):
    // the database connection must not be shared between a fake clock and
    // the real one.
    Future<void> untilUploadEnds(SellController sell) async {
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (sell.phase == UploadPhase.uploading && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }

    SellController app(AppDatabase db, {ListingRepository? listings, ListingPublisher? publisher}) =>
        SellController(listings ?? ListingRepository(), ActivityRepository(), draftStore: DraftLocalDataSource(db), publisher: publisher);

    test('save, restart, resume, update, restart, delete, restart', () async {
      final db1 = open(seed: true);
      final first = app(db1);
      await first.loadSavedDrafts();
      expect(first.savedDrafts.map((d) => d.id), ['d1', 'd2']);
      first
        ..startDraft('phones')
        ..setTitle('Pixel 7')
        ..setDescription('Like new')
        ..setPrice('42 000')
        ..setField('model', 'Pixel 7')
        ..setField('storage', '256 GB')
        ..setCondition(ItemCondition.likeNew)
        ..toggleOffers()
        ..saveDraft();
      await first.flushDraftWrites();
      first.dispose();
      await db1.close();

      // Restart: the draft is still there, on top, with everything typed.
      final db2 = open(seed: true);
      final second = app(db2);
      await second.loadSavedDrafts();
      expect(second.savedDrafts, hasLength(3));
      final saved = second.savedDrafts.first;
      expect(saved.title.en, 'Pixel 7');
      second.resumeDraft(saved);
      expect(second.draft!.price, '42000');
      expect(second.draft!.fieldValues['model'], 'Pixel 7');
      expect(second.draft!.fieldValues['storage'], '256 GB');
      expect(second.draft!.condition, ItemCondition.likeNew);
      expect(second.draft!.openToOffers, isFalse);

      // Update it: same id, still one row.
      second
        ..setPrice('39000')
        ..saveDraft();
      await second.flushDraftWrites();
      expect(second.savedDrafts.first.id, saved.id);
      second.dispose();
      await db2.close();

      final db3 = open(seed: true);
      final third = app(db3);
      await third.loadSavedDrafts();
      expect(third.savedDrafts, hasLength(3));
      expect(third.savedDrafts.first.id, saved.id);
      expect(third.savedDrafts.first.price, '39000');

      third.deleteDraft(saved.id);
      third.deleteDraft('d2');
      await third.flushDraftWrites();
      third.dispose();
      await db3.close();

      final db4 = open(seed: true);
      final fourth = app(db4);
      await fourth.loadSavedDrafts();
      expect(fourth.savedDrafts.map((d) => d.id), ['d1']);
      fourth.dispose();
    });

    test('a listing published offline is kept on the phone until it is published', () async {
      final db1 = open();
      final api = FakeListingApiService();
      final first = app(db1);
      first
        ..startDraft('home')
        ..setTitle('Oak shelf')
        ..setPrice('3000')
        ..publish(online: false);
      expect(first.phase, UploadPhase.waitingForNetwork);
      await first.flushDraftWrites();
      first.dispose();
      await db1.close();

      // The app was closed while offline.
      final db2 = open();
      final repo = ListingRepository.remote(api: api);
      final cubit = ListingCubit(repo);
      final second = app(db2, listings: repo, publisher: cubit.publish);
      await second.loadSavedDrafts();
      final kept = second.savedDrafts.single;
      expect(kept.title.en, 'Oak shelf');
      expect(kept.uploadFailed, isTrue);

      // Back online: finish it from the dashboard; it reaches the backend and
      // leaves the drafts.
      second
        ..showFailedUpload(kept)
        ..retry();
      await untilUploadEnds(second);
      expect(second.phase, UploadPhase.done);
      expect(api.created.single.title, 'Oak shelf');
      expect(second.savedDrafts, isEmpty);
      await second.flushDraftWrites();
      expect(await DraftLocalDataSource(db2).count(), 0);
      second.dispose();
      await cubit.close();
      repo.dispose();
    });

    test('a backend failure keeps the draft on the phone', () async {
      final db = open();
      final api = FakeListingApiService()..failWith = const ApiException(ApiErrorKind.network, 'Connection refused');
      final repo = ListingRepository.remote(api: api);
      final cubit = ListingCubit(repo);
      final sell = app(db, listings: repo, publisher: cubit.publish);
      sell
        ..startDraft('phones')
        ..setTitle('Pixel 7')
        ..setPrice('42000')
        ..publish(online: true);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.failed);
      await sell.flushDraftWrites();
      final stored = await DraftLocalDataSource(db).getAll();
      expect(stored.single.title.en, 'Pixel 7');
      expect(stored.single.uploadFailed, isTrue);
      sell.dispose();
      await cubit.close();
      repo.dispose();
    });

    test('an unreadable database keeps the drafts in memory and reports the error', () async {
      File(path).writeAsStringSync('this is not a database');
      final activity = ActivityRepository();
      final sell = SellController(ListingRepository(), activity, draftStore: DraftLocalDataSource(open()));
      await sell.loadSavedDrafts();
      expect(sell.draftStoreError, isNotNull);
      expect(sell.savedDrafts.map((d) => d.id), ['d1', 'd2']);
      // Saving still works in memory and never throws.
      sell
        ..startDraft('home')
        ..setTitle('Lamp')
        ..saveDraft();
      await sell.flushDraftWrites();
      expect(sell.savedDrafts.first.title.en, 'Lamp');
      sell.dispose();
    });

    test('without a store the controller behaves as before (memory only)', () async {
      final sell = SellController(ListingRepository(), ActivityRepository());
      await sell.loadSavedDrafts();
      sell
        ..startDraft('home')
        ..setTitle('Lamp')
        ..saveDraft();
      await sell.flushDraftWrites();
      expect(sell.savedDrafts.map((d) => d.title.en).first, 'Lamp');
      expect(sell.draftStoreError, isNull);
      sell.dispose();
    });
  });
}
