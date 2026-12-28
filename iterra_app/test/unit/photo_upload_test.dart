import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:iterra/core/l10n/localized_text.dart';
import 'package:iterra/core/utils/cloudinary_urls.dart';
import 'package:iterra/data/local/app_database.dart';
import 'package:iterra/data/local/draft_local_data_source.dart';
import 'package:iterra/data/models/listing_draft.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/photos/photo_file_store.dart';
import 'package:iterra/data/photos/photo_issue.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/image_upload_api.dart';
import 'package:iterra/data/remote/listing_api_service.dart';
import 'package:iterra/data/repositories/activity_repository.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/listings/logic/listing_cubit.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fakes/fake_listing_api_service.dart';
import '../fakes/fake_photo_services.dart';

/// Real product photos in the sell flow: gallery, copies on the phone,
/// SQLite drafts, upload, publish, offline and retry. The gallery, the
/// upload endpoint and the backend are fakes; the database is a real
/// SQLite file (FFI) so "restarting the app" reopens the same file.
void main() {
  late Directory dir;
  late String dbPath;
  final opened = <AppDatabase>[];
  final cleanups = <Future<void> Function()>[];

  AppDatabase open() {
    final db = AppDatabase(factory: databaseFactoryFfiNoIsolate, path: dbPath, seedDemoDrafts: false);
    opened.add(db);
    return db;
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('iterra_photos_test');
    dbPath = '${dir.path}/iterra.db';
  });

  tearDown(() async {
    for (final c in cleanups) {
      await c();
    }
    cleanups.clear();
    for (final db in opened) {
      await db.close();
    }
    opened.clear();
    dir.deleteSync(recursive: true);
  });

  Future<void> untilIdle(SellController sell) async {
    for (var i = 0; i < 200 && sell.phase == UploadPhase.uploading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  /// One "app run": a controller on [db] with the fake photo services,
  /// publishing through a ListingCubit to [api].
  SellController app(AppDatabase db, FakePhotos photos, {FakeListingApiService? api, bool withPublisher = true}) {
    final repo = api == null ? ListingRepository() : ListingRepository.remote(api: api);
    final cubit = ListingCubit(repo);
    final sell = SellController(repo, ActivityRepository(),
        draftStore: DraftLocalDataSource(db), photos: photos.services, publisher: withPublisher && api != null ? cubit.publish : null);
    cleanups.add(() async {
      await untilIdle(sell);
      await sell.flushDraftWrites();
      sell.dispose();
      await cubit.close();
      repo.dispose();
    });
    return sell;
  }

  Future<void> untilUploadEnds(SellController sell) async {
    final end = DateTime.now().add(const Duration(seconds: 10));
    await Future<void>.delayed(Duration.zero);
    while (sell.phase == UploadPhase.uploading && DateTime.now().isBefore(end)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> fillForm(SellController sell, FakePhotos photos, {int count = 2}) async {
    sell
      ..startDraft('home')
      ..setTitle('Oak shelf')
      ..setPrice('3000');
    photos.picker.willReturn([for (var i = 0; i < count; i++) photos.galleryPhoto('p$i.jpg', seed: i)]);
    expect(await sell.pickPhotos(), isNull);
  }

  group('picking photos', () {
    test('a new draft starts without photos; chosen photos are copied in and shown in order', () async {
      final photos = FakePhotos();
      final sell = app(open(), photos);
      sell.startDraft('clothing');
      expect(sell.usesRealPhotos, isTrue);
      expect(sell.draft!.photos, isEmpty);

      photos.picker.willReturn([photos.galleryPhoto('a.jpg'), photos.galleryPhoto('b.png', bytes: pngBytes())]);
      expect(await sell.pickPhotos(), isNull);
      final added = sell.draft!.photos;
      expect(added, hasLength(2));
      expect(added.every((p) => p.isReal && !p.isUploaded), isTrue);
      expect(added.map((p) => p.localPath), [startsWith('/app/draft_photos/'), endsWith('.png')]);
      expect(photos.files.stored.keys, added.map((p) => p.localPath));
      expect(photos.picker.limits, [8], reason: 'the gallery is asked for the free slots only');
      expect(photos.uploader.calls, 0, reason: 'nothing is uploaded before publishing');
    });

    test('cancelling the gallery changes nothing and reports nothing', () async {
      final photos = FakePhotos();
      final sell = app(open(), photos)..startDraft('home');
      photos.picker.willReturn([]);
      expect(await sell.pickPhotos(), isNull);
      expect(sell.draft!.photos, isEmpty);
      expect(sell.isPicking, isFalse);
    });

    test('invalid and oversized files are refused; the valid ones of the same choice are kept', () async {
      final photos = FakePhotos();
      final sell = app(open(), photos)..startDraft('home');
      photos.picker.willReturn([
        photos.galleryPhoto('ok.jpg'),
        photos.galleryPhoto('notes.jpg', bytes: utf8.encode('this is a text file, not a photo')),
      ]);
      expect(await sell.pickPhotos(), PhotoIssue.unsupportedType);
      photos.picker.willReturn([photos.galleryPhoto('huge.jpg', bytes: jpegBytes(PhotoLimits.maxBytes))]);
      expect(await sell.pickPhotos(), PhotoIssue.tooLarge);
      expect(sell.draft!.photos, hasLength(1));
    });

    test('permission denied and gallery errors are reported, never thrown', () async {
      final photos = FakePhotos();
      final sell = app(open(), photos)..startDraft('home');
      photos.picker.willThrow(const PhotoException(PhotoIssue.permissionDenied, 'photo_access_denied'));
      expect(await sell.pickPhotos(), PhotoIssue.permissionDenied);
      photos.picker.willThrow(StateError('plugin crashed'));
      expect(await sell.pickPhotos(), PhotoIssue.pickFailed);
      expect(sell.isPicking, isFalse);
      expect(sell.draft!.photos, isEmpty);
    });

    test('8 photos at most: the gallery gets the free slots, extra photos are left out', () async {
      final photos = FakePhotos();
      final sell = app(open(), photos)..startDraft('home');
      photos.picker.willReturn([for (var i = 0; i < 6; i++) photos.galleryPhoto('a$i.jpg', seed: i)]);
      await sell.pickPhotos();
      photos.picker.willReturn([for (var i = 0; i < 4; i++) photos.galleryPhoto('b$i.jpg', seed: 10 + i)]);
      expect(await sell.pickPhotos(), PhotoIssue.tooMany);
      expect(photos.picker.limits, [8, 2]);
      expect(sell.draft!.photos, hasLength(8));
      expect(await sell.pickPhotos(), PhotoIssue.tooMany);
      expect(photos.picker.limits, [8, 2], reason: 'full: the gallery is not opened');
    });

    test('the same photo twice raises the duplicate warning', () async {
      final photos = FakePhotos();
      final sell = app(open(), photos)..startDraft('home');
      final path = photos.galleryPhoto('same.jpg');
      photos.picker.willReturn([path]);
      await sell.pickPhotos();
      expect(sell.draft!.duplicateWarning, isFalse);
      photos.picker.willReturn([path]);
      await sell.pickPhotos();
      expect(sell.draft!.duplicateWarning, isTrue);
      sell.resolveDuplicate(remove: true);
      expect(sell.draft!.photos, hasLength(1));
    });
  });

  group('draft persistence', () {
    test('photos survive a restart, removal is saved, and files go only when no draft uses them', () async {
      final photos = FakePhotos();
      final db1 = open();
      final first = app(db1, photos);
      await first.loadSavedDrafts();
      await fillForm(first, photos, count: 3);
      final paths = first.draft!.photos.map((p) => p.localPath!).toList();
      first.saveDraft();
      await first.flushDraftWrites();
      await db1.close();

      // Restart: the draft and its three photos are read back.
      final second = app(open(), photos);
      await second.loadSavedDrafts();
      final saved = second.savedDrafts.single;
      expect(saved.photos.map((p) => p.localPath), paths);
      expect(saved.photoCount, 3);
      second.resumeDraft(saved);
      await second.checkPhotoFiles();
      expect(second.draft!.photos.map((p) => p.localPath), paths);
      expect(second.hasLostPhotos, isFalse);

      // Remove the second photo: the saved draft still refers to it until
      // the form is saved, so its file stays.
      second.removePhoto(1);
      await second.flushDraftWrites();
      await Future<void>.delayed(Duration.zero);
      expect(photos.files.stored.keys, containsAll(paths));

      second.saveDraft();
      await second.flushDraftWrites();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final reread = await DraftLocalDataSource(opened.last).getAll();
      expect(reread.single.photos.map((p) => p.localPath), [paths[0], paths[2]]);
      expect(photos.files.stored.keys, unorderedEquals([paths[0], paths[2]]), reason: 'now unused: deleted');

      // Deleting the draft deletes its photo rows and, then, its files.
      second.deleteDraft(saved.id);
      await second.flushDraftWrites();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final db = await opened.last.database;
      expect(await db.query(DraftLocalDataSource.photosTable), isEmpty);
      expect(photos.files.stored, isEmpty);
    });

    test('a photo no longer on the phone is marked, blocks publishing, and can be replaced', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final db1 = open();
      final first = app(db1, photos);
      await fillForm(first, photos, count: 2);
      final gone = first.draft!.photos.last.localPath!;
      first.saveDraft();
      await first.flushDraftWrites();
      await db1.close();

      photos.files.stored.remove(gone); // e.g. app data partly cleared
      final second = app(open(), photos, api: api);
      await second.loadSavedDrafts();
      second.resumeDraft(second.savedDrafts.single);
      await second.checkPhotoFiles();
      expect(second.hasLostPhotos, isTrue);
      expect(second.draft!.photos.last.missing, isTrue);

      // Publishing anyway stops before the backend, keeps the draft.
      second.publish(online: true);
      await untilUploadEnds(second);
      expect(second.phase, UploadPhase.failed);
      expect(second.photoUploadIssue, PhotoIssue.missingFile);
      expect(api.created, isEmpty);
      expect(second.savedDrafts.single.uploadFailed, isTrue);

      // Recover: remove it, add another, publish.
      second.removePhoto(1);
      photos.picker.willReturn([photos.galleryPhoto('new.jpg', seed: 9)]);
      await second.pickPhotos();
      second.publish(online: true);
      await untilUploadEnds(second);
      expect(second.phase, UploadPhase.done);
      expect(api.created.single.imageRefs, hasLength(2));
    });
  });

  group('upload and publish', () {
    test('photos are uploaded, then the listing is published with their secure URLs', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final sell = app(open(), photos, api: api);
      await sell.loadSavedDrafts();
      await fillForm(sell, photos, count: 3);
      final ids = sell.draft!.photos.map((p) => p.id!).toList();

      sell.publish(online: true);
      expect(sell.queue, hasLength(3));
      await untilUploadEnds(sell);

      expect(sell.phase, UploadPhase.done);
      expect(photos.uploader.uploadedIds, ids);
      final sent = api.created.single;
      expect(sent.imageRefs, [for (final id in ids) FakeImageUploadApi.urlFor(id)]);
      expect(sent.imageRefs.every((u) => u.startsWith('https://')), isTrue);
      expect(sent.photoCount, 3);
      expect(sent.publishKey, startsWith('pk_'));
      final listing = sell.savedDrafts.isEmpty ? api.stored.single.toListing(now: DateTime.now()) : null;
      expect(listing!.imageUrls, sent.imageRefs, reason: 'the stored listing shows its real photos');

      // Published: the draft is gone from the phone, and so are its files.
      await sell.flushDraftWrites();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(await DraftLocalDataSource(opened.last).count(), 0);
      sell.startDraft('home');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });

    test('a failed upload keeps the draft; retry uploads only what is missing and publishes once', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final sell = app(open(), photos, api: api);
      await fillForm(sell, photos, count: 3);
      photos.uploader.failAtCall = 2; // the connection drops on photo 2

      sell.publish(online: true);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.failed);
      expect(sell.photoUploadIssue, isNull, reason: 'a network failure: retrying is enough');
      expect(sell.queue.map((q) => q.failed), [false, true, false]);
      expect(api.created, isEmpty, reason: 'never published with a missing image');

      // The uploaded URL of photo 1 is already saved with the draft.
      await sell.flushDraftWrites();
      final saved = (await DraftLocalDataSource(opened.last).getAll()).single;
      expect(saved.uploadFailed, isTrue);
      expect(saved.photos.map((p) => p.remoteUrl != null), [true, false, false]);
      expect(saved.publishKey, isNotNull);

      sell.retry();
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.done);
      expect(photos.uploader.uploadedIds, hasLength(3), reason: 'photo 1 was not uploaded again');
      expect(photos.uploader.storedImages, 3);
      expect(api.stored, hasLength(1));
    });

    test('a lost answer while publishing: the retry returns the same listing, no duplicate', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService()..loseNextAnswer = true;
      final sell = app(open(), photos, api: api);
      await fillForm(sell, photos, count: 2);

      sell.publish(online: true);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.failed);
      expect(sell.publishError, ApiErrorKind.timeout);
      expect(api.stored, hasLength(1), reason: 'the server did store it');

      sell.retry();
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.done);
      expect(api.stored, hasLength(1), reason: 'same publish key: no second listing');
      expect(sell.publishedListingId, 'srv${api.stored.single.id}');
      expect(photos.uploader.calls, 2, reason: 'photos were not uploaded again');
    });

    test('a photo refused by the server is reported as a photo problem', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final sell = app(open(), photos, api: api);
      await fillForm(sell, photos, count: 1);
      photos.uploader.failWith = const ApiException(ApiErrorKind.invalidRequest, 'HTTP 415', statusCode: 415);
      sell.publish(online: true);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.failed);
      expect(sell.photoUploadIssue, PhotoIssue.unsupportedType);
      expect(api.created, isEmpty);
    });

    test('upload service down (503) or Cloudinary failing (502): retry later works', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final sell = app(open(), photos, api: api);
      await fillForm(sell, photos, count: 1);
      photos.uploader.failWith = const ApiException(ApiErrorKind.server, 'HTTP 502', statusCode: 502);
      sell.publish(online: true);
      await untilUploadEnds(sell);
      expect((sell.phase, sell.photoUploadIssue, api.created.length), (UploadPhase.failed, null, 0));
      photos.uploader.failWith = null;
      sell.retry();
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.done);
      expect(api.created, hasLength(1));
    });

    test('offline: saved with its photos; after a restart the retry uploads and publishes once', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final db1 = open();
      final first = app(db1, photos, api: api);
      await fillForm(first, photos, count: 2);
      first.publish(online: false);
      expect(first.phase, UploadPhase.waitingForNetwork);
      expect(photos.uploader.calls, 0);
      await first.flushDraftWrites();
      await db1.close();

      // The app was closed while offline.
      final second = app(open(), photos, api: api);
      await second.loadSavedDrafts();
      final kept = second.savedDrafts.single;
      expect(kept.uploadFailed, isTrue);
      expect(kept.photos, hasLength(2));
      expect(kept.publishKey, isNotNull);
      expect(photos.files.stored, hasLength(2), reason: 'start-up clean-up keeps the files of saved drafts');

      second.showFailedUpload(kept);
      expect(second.queue.map((q) => q.progress), [0, 0]);
      second.retry();
      await untilUploadEnds(second);
      expect(second.phase, UploadPhase.done);
      expect(api.stored, hasLength(1));
      expect(api.created.single.publishKey, kept.publishKey);
      expect(second.savedDrafts, isEmpty);
    });

    test('retry while an upload is running does not start a second one', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final sell = app(open(), photos, api: api);
      await fillForm(sell, photos, count: 2);
      sell
        ..publish(online: true)
        ..retry()
        ..publish(online: true);
      await untilUploadEnds(sell);
      expect(photos.uploader.calls, 2);
      expect(api.stored, hasLength(1));
    });
  });

  group('crash safety: what is on disk before each network step', () {
    /// What would survive if the app were killed right now: a copy of the
    /// SQLite file (and its journal, if a write is half done). Null when the
    /// database file does not exist yet (nothing would survive).
    String? crashSnapshot(String name) {
      if (!File(dbPath).existsSync()) return null;
      final copy = '${dir.path}/$name.db';
      File(dbPath).copySync(copy);
      for (final suffix in ['-journal', '-wal', '-shm']) {
        final f = File('$dbPath$suffix');
        if (f.existsSync()) f.copySync('$copy$suffix');
      }
      return copy;
    }

    AppDatabase openAt(String path) {
      final db = AppDatabase(factory: databaseFactoryFfiNoIsolate, path: path, seedDemoDrafts: false);
      opened.add(db);
      return db;
    }

    Future<void> untilCalls(FakeImageUploadApi uploader, int n) async {
      for (var i = 0; i < 400 && uploader.calls < n; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(uploader.calls, n);
    }

    test('the draft and its publish key are on disk before the first photo is sent', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final sell = app(open(), photos, api: api);
      await sell.loadSavedDrafts(); // start-up: the database is open
      await fillForm(sell, photos, count: 2);
      String? atFirstSend;
      photos.uploader
        ..onCallStart = (call) {
          if (call == 1) atFirstSend = crashSnapshot('at_first_send');
        }
        ..hangAtCall = 1; // killed while photo 1 is being sent

      sell.publish(online: true);
      await untilCalls(photos.uploader, 1);
      final key = sell.savedDrafts.first.publishKey;
      expect(key, startsWith('pk_'));
      expect(atFirstSend, isNotNull, reason: 'the database file must exist before the first upload');

      // Restart from what was on disk when photo 1 started.
      final restarted = app(openAt(atFirstSend!), photos, api: api);
      await restarted.loadSavedDrafts();
      final kept = restarted.savedDrafts.single;
      expect(kept.uploadFailed, isTrue);
      expect(kept.photos, hasLength(2));
      expect(kept.publishKey, key, reason: 'same key after the restart: no duplicate listing possible');

      restarted.showFailedUpload(kept);
      restarted.retry();
      await untilUploadEnds(restarted);
      expect(restarted.phase, UploadPhase.done);
      expect(api.stored, hasLength(1));
      expect(api.created.single.publishKey, key);
    });

    test('killed after photo 1 is uploaded, before photo 2 starts: the restart keeps its URL and does not upload it again', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final sell = app(open(), photos, api: api);
      await sell.loadSavedDrafts(); // start-up: the database is open
      await fillForm(sell, photos, count: 3);
      final ids = sell.draft!.photos.map((p) => p.id!).toList();
      String? beforeSecond;
      photos.uploader
        ..onCallStart = (call) {
          if (call == 2) beforeSecond = crashSnapshot('before_second');
        }
        ..hangAtCall = 2; // the app is killed as photo 2 starts

      sell.publish(online: true);
      await untilCalls(photos.uploader, 2);
      expect(photos.uploader.uploadedIds, [ids[0]]);
      expect(api.created, isEmpty);

      // Only what was on disk when photo 2 started survives.
      final restarted = app(openAt(beforeSecond!), photos, api: api);
      await restarted.loadSavedDrafts();
      final kept = restarted.savedDrafts.single;
      expect(kept.photos.map((p) => p.remoteUrl), [FakeImageUploadApi.urlFor(ids[0]), null, null],
          reason: 'the URL of photo 1 was written before photo 2 was sent');
      expect(kept.photos.first.publicId, 'iterra/listings/${ids[0]}');
      expect(kept.publishKey, isNotNull);

      restarted.showFailedUpload(kept);
      expect(restarted.queue.map((q) => q.progress), [1, 0, 0]);
      restarted.retry();
      await untilUploadEnds(restarted);

      expect(restarted.phase, UploadPhase.done);
      expect(photos.uploader.uploadedIds.where((id) => id == ids[0]), hasLength(1), reason: 'photo 1 was not uploaded again');
      expect(photos.uploader.uploadedIds, [ids[0], ids[1], ids[2]]);
      expect(api.stored, hasLength(1));
      expect(api.created.single.imageRefs, [for (final id in ids) FakeImageUploadApi.urlFor(id)]);
      expect(api.created.single.publishKey, kept.publishKey);
    });

    test('the listing is sent only once every uploaded URL is on disk', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final db = open();
      final repo = ListingRepository.remote(api: api);
      final cubit = ListingCubit(repo);
      String? atPublish;
      final sell = SellController(repo, ActivityRepository(), draftStore: DraftLocalDataSource(db), photos: photos.services,
          publisher: (listing) {
        atPublish = crashSnapshot('at_publish');
        return cubit.publish(listing);
      });
      cleanups.add(() async {
        await untilIdle(sell);
        await sell.flushDraftWrites();
        sell.dispose();
        await cubit.close();
        repo.dispose();
      });
      await sell.loadSavedDrafts(); // start-up: the database is open
      await fillForm(sell, photos, count: 3);
      final ids = sell.draft!.photos.map((p) => p.id!).toList();

      sell.publish(online: true);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.done);

      final onDisk = (await DraftLocalDataSource(openAt(atPublish!)).getAll()).single;
      expect(onDisk.photos.map((p) => p.remoteUrl), [for (final id in ids) FakeImageUploadApi.urlFor(id)]);
      expect(onDisk.publishKey, api.created.single.publishKey);
    });

    test('a draft that cannot be written stops the upload before anything is sent; retry works once it can', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final db = open();
      final store = _FlakyDraftStore(db)..failSaves = true;
      final repo = ListingRepository.remote(api: api);
      final cubit = ListingCubit(repo);
      final sell = SellController(repo, ActivityRepository(), draftStore: store, photos: photos.services, publisher: cubit.publish);
      cleanups.add(() async {
        await untilIdle(sell);
        await sell.flushDraftWrites();
        sell.dispose();
        await cubit.close();
        repo.dispose();
      });
      await fillForm(sell, photos, count: 2);

      sell.publish(online: true);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.failed);
      expect(sell.draftNotSaved, isTrue);
      expect(sell.draftStoreError, isNotNull);
      expect(photos.uploader.calls, 0, reason: 'nothing is sent before the draft is safely on the phone');
      expect(api.created, isEmpty);

      store.failSaves = false;
      sell.retry();
      expect(sell.draftNotSaved, isFalse);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.done);
      expect(photos.uploader.calls, 2);
      expect(api.stored, hasLength(1));
    });

    test('a URL that cannot be written stops before the next photo and never publishes', () async {
      final photos = FakePhotos();
      final api = FakeListingApiService();
      final db = open();
      final store = _FlakyDraftStore(db);
      final repo = ListingRepository.remote(api: api);
      final cubit = ListingCubit(repo);
      final sell = SellController(repo, ActivityRepository(), draftStore: store, photos: photos.services, publisher: cubit.publish);
      cleanups.add(() async {
        await untilIdle(sell);
        await sell.flushDraftWrites();
        sell.dispose();
        await cubit.close();
        repo.dispose();
      });
      await fillForm(sell, photos, count: 3);
      // Disk full after photo 1 is uploaded.
      photos.uploader.onCallStart = (call) {
        if (call == 1) store.failSaves = true;
      };

      sell.publish(online: true);
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.failed);
      expect(sell.draftNotSaved, isTrue);
      expect(photos.uploader.calls, 1, reason: 'photo 2 is not sent while the URL of photo 1 is not on disk');
      expect(sell.queue.map((q) => q.failed), [false, true, false]);
      expect(api.created, isEmpty);

      store.failSaves = false;
      photos.uploader.onCallStart = null;
      sell.retry();
      await untilUploadEnds(sell);
      expect(sell.phase, UploadPhase.done);
      expect(photos.uploader.calls, 3, reason: 'photo 1 (URL kept in memory) is not sent again');
      expect(api.stored, hasLength(1));
    });
  });

  group('SQLite schema v2', () {
    test('a v1 database (before photos) is upgraded in place, drafts kept', () async {
      // Create the file exactly as the previous app version did.
      final v1 = await databaseFactoryFfiNoIsolate.openDatabase(dbPath,
          options: OpenDatabaseOptions(
              version: 1,
              onCreate: (db, _) async {
                for (final sql in AppDatabase.migrations[0]) {
                  await db.execute(sql);
                }
              }));
      await v1.insert(
          DraftLocalDataSource.table,
          DraftLocalDataSource.toRow(
              const SavedDraft(id: 'd7', title: LocalizedText.all('Old draft'), categoryId: 'home', photoCount: 3, uploadFailed: true),
              createdAt: 1,
              updatedAt: 1)
            ..removeWhere((column, _) => const {'quantity', 'wilaya_id', 'variants'}.contains(column))); // added later
      await v1.close();

      final db = open();
      final store = DraftLocalDataSource(db);
      final old = (await store.getAll()).single;
      expect(await (await db.database).getVersion(), AppDatabase.version);
      expect((old.id, old.title.en, old.photoCount, old.uploadFailed, old.photos.length, old.publishKey), ('d7', 'Old draft', 3, true, 0, null));

      // A v1 draft resumed with real photos has none to restore (they were
      // simulated); the user adds real ones.
      final photos = FakePhotos();
      final sell = app(db, photos);
      await sell.loadSavedDrafts();
      sell.resumeDraft(sell.savedDrafts.single);
      expect(sell.draft!.photos, isEmpty);
    });

    test('photos and the publish key are stored, replaced and deleted with their draft', () async {
      final db = open();
      final store = DraftLocalDataSource(db);
      const photo = SavedPhoto(id: 'ph_a', localPath: '/x/a.jpg', sizeBytes: 1234, remoteUrl: 'https://res.cloudinary.com/demo/image/upload/a.jpg', publicId: 'iterra/listings/ph_a');
      await store.save(const SavedDraft(
          id: 'd1', title: LocalizedText.all('Lamp'), categoryId: 'home', photoCount: 2, uploadFailed: true,
          condition: ItemCondition.good, publishKey: 'pk_1', photos: [photo, SavedPhoto(id: 'ph_b', localPath: '/x/b.jpg', sizeBytes: 9)]));
      var read = (await store.getById('d1'))!;
      expect(read.publishKey, 'pk_1');
      expect([for (final p in read.photos) (p.id, p.localPath, p.sizeBytes, p.remoteUrl)], [
        ('ph_a', '/x/a.jpg', 1234, photo.remoteUrl),
        ('ph_b', '/x/b.jpg', 9, null),
      ]);

      await store.save(const SavedDraft(id: 'd1', title: LocalizedText.all('Lamp'), categoryId: 'home', photoCount: 1, uploadFailed: false, photos: [photo]));
      read = (await store.getById('d1'))!;
      expect(read.photos.map((p) => p.id), ['ph_a']);
      expect(read.publishKey, isNull);

      expect(await store.delete('d1'), isTrue);
      final raw = await db.database;
      expect(await raw.query(DraftLocalDataSource.photosTable), isEmpty);
      expect(await raw.query(DraftLocalDataSource.publishKeysTable), isEmpty);
    });

    test('the schema refuses a non-HTTPS uploaded URL', () async {
      final raw = await open().database;
      await raw.insert(DraftLocalDataSource.table,
          DraftLocalDataSource.toRow(const SavedDraft(id: 'd1', title: LocalizedText.all('x'), categoryId: 'home', photoCount: 1, uploadFailed: false), createdAt: 1, updatedAt: 1));
      expect(
          () => raw.insert(DraftLocalDataSource.photosTable,
              DraftLocalDataSource.photoToRow('d1', 0, const SavedPhoto(id: 'p', localPath: '/a', sizeBytes: 1, remoteUrl: 'http://insecure/a.jpg'))),
          throwsA(isA<DatabaseException>()));
    });
  });

  group('photo files on the phone (real files)', () {
    late Directory store;
    late DevicePhotoFileStore files;

    setUp(() {
      store = Directory('${dir.path}/draft_photos');
      files = DevicePhotoFileStore(directory: () async => store);
    });

    File source(String name, List<int> bytes) => File('${dir.path}/$name')..writeAsBytesSync(bytes);

    test('a picked photo is checked, copied in and named by its id', () async {
      final f = await files.importPhoto(source('cache.jpg', jpegBytes()).path);
      expect(f.id, matches(RegExp(r'^ph_[a-z0-9]{20}$')));
      expect(f.path, p.join(store.path, '${f.id}.jpg'));
      expect(File(f.path).readAsBytesSync(), jpegBytes());
      expect(f.bytes, jpegBytes().length);
      final png = await files.importPhoto(source('x.bin', pngBytes()).path);
      expect(png.path, endsWith('.png'), reason: 'the type comes from the content');
    });

    test('wrong type, empty, too large and vanished files are refused', () async {
      Future<PhotoIssue?> issueOf(String path) async {
        try {
          await files.importPhoto(path);
          return null;
        } on PhotoException catch (e) {
          return e.issue;
        }
      }

      expect(await issueOf(source('doc.jpg', utf8.encode('%PDF-1.7 not an image')).path), PhotoIssue.unsupportedType);
      expect(await issueOf(source('gif.jpg', utf8.encode('GIF89a......')).path), PhotoIssue.unsupportedType);
      expect(await issueOf(source('empty.jpg', []).path), PhotoIssue.unreadable);
      final big = File('${dir.path}/big.jpg')..writeAsBytesSync(jpegBytes(0));
      (big.openSync(mode: FileMode.append)..setPositionSync(PhotoLimits.maxBytes + 1)..writeByteSync(0)).closeSync();
      expect(await issueOf(big.path), PhotoIssue.tooLarge);
      expect(await issueOf('${dir.path}/never-existed.jpg'), PhotoIssue.unreadable);
      expect(store.existsSync() ? store.listSync() : const [], isEmpty, reason: 'nothing refused is kept');
    });

    test('duplicates are detected by content; clean-up keeps referenced files only', () async {
      final a = await files.importPhoto(source('a.jpg', jpegBytes(500, 1)).path);
      final b = await files.importPhoto(source('b.jpg', jpegBytes(500, 1)).path);
      final c = await files.importPhoto(source('c.jpg', jpegBytes(500, 2)).path);
      expect(await files.isDuplicate(b.path, [a.path]), isTrue);
      expect(await files.isDuplicate(c.path, [a.path, b.path]), isFalse);

      expect(await files.deleteUnreferenced({a.path, c.path}), 1);
      expect(await files.exists(b.path), isFalse);
      expect(await files.exists(a.path), isTrue);
      expect(await files.exists(c.path), isTrue);
    });
  });

  group('HTTP: upload endpoint and listing request', () {
    test('a photo is sent as multipart with its id; the secure URL is returned', () async {
      final photo = File('${dir.path}/ph_abcdefgh12.jpg')..writeAsBytesSync(jpegBytes());
      late http.BaseRequest seen;
      late String body;
      final api = HttpImageUploadApi(
        baseUrl: 'http://10.0.2.2:8000/',
        client: MockClient((req) async {
          seen = req;
          body = latin1.decode(req.bodyBytes);
          return http.Response(
              jsonEncode({
                'items': [
                  {'secure_url': 'https://res.cloudinary.com/demo/image/upload/v1/iterra/listings/ph_abcdefgh12.jpg', 'public_id': 'iterra/listings/ph_abcdefgh12', 'width': 1, 'height': 1, 'bytes': 4, 'format': 'jpg'},
                ],
              }),
              201);
        }),
      );
      final progress = <double>[];
      final up = await api.upload(photo.path, photoId: 'ph_abcdefgh12', onProgress: progress.add);
      expect(seen.url.toString(), 'http://10.0.2.2:8000/uploads/images');
      expect(seen.headers['content-type'], startsWith('multipart/form-data'));
      expect(body, contains('name="photo_ids"'));
      expect(body, contains('ph_abcdefgh12'));
      expect(body, contains('name="files"; filename="ph_abcdefgh12.jpg"'));
      expect(up.secureUrl, startsWith('https://res.cloudinary.com/'));
      expect(up.publicId, 'iterra/listings/ph_abcdefgh12');
      expect(progress.last, 1.0);
      expect(body, isNot(contains('api_secret')));
    });

    test('refusals, server failures, bad answers and missing files are typed errors', () async {
      final photo = File('${dir.path}/p.jpg')..writeAsBytesSync(jpegBytes());
      Future<Object?> errorFor(http.Response r, {String? path}) async {
        try {
          await HttpImageUploadApi(baseUrl: 'http://x', client: MockClient((_) async => r)).upload(path ?? photo.path, photoId: 'ph_abcdefgh12');
          return null;
        } catch (e) {
          return e;
        }
      }

      expect(await errorFor(http.Response('{"detail":"Image 1 is not a JPEG, PNG or WebP file."}', 415)),
          isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.invalidRequest).having((e) => e.statusCode, 'code', 415));
      expect(await errorFor(http.Response('{"detail":"too large"}', 413)), isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.invalidRequest));
      expect(await errorFor(http.Response('{"detail":"The image service failed. Try again later."}', 502)), isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.server));
      expect(await errorFor(http.Response('{"detail":"Image upload is not configured on this server."}', 503)), isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.server));
      expect(await errorFor(http.Response('{"items":[{"secure_url":"http://insecure/x.jpg","public_id":"x"}]}', 201)),
          isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.badResponse));
      expect(await errorFor(http.Response('<html>', 201)), isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.badResponse));
      expect(await errorFor(http.Response('{}', 201), path: '${dir.path}/gone.jpg'), isA<PhotoException>().having((e) => e.issue, 'issue', PhotoIssue.missingFile));
    });

    test('an unreachable server is a network error', () async {
      final photo = File('${dir.path}/p.jpg')..writeAsBytesSync(jpegBytes());
      final api = HttpImageUploadApi(baseUrl: 'http://x', client: MockClient((_) async => throw http.ClientException('Connection refused')));
      await expectLater(api.upload(photo.path, photoId: 'ph_abcdefgh12'), throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.network)));
    });

    test('POST /listings carries image_refs and the Idempotency-Key header', () async {
      late http.Request seen;
      final api = HttpListingApiService(
        baseUrl: 'http://x',
        client: MockClient((req) async {
          seen = req;
          final b = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
              jsonEncode({
                ...b,
                'id': 4, 'status': 'active', 'created_at': '2026-12-10T10:00:00Z',
              }),
              201);
        }),
      );
      const urls = ['https://res.cloudinary.com/demo/image/upload/v1/a.jpg', 'https://res.cloudinary.com/demo/image/upload/v1/b.jpg'];
      final dto = await api.createListing(const NewListing(
          title: 'Lamp', description: '', price: 900, categoryId: 'home', condition: ItemCondition.good, wilayaId: 'alger',
          sellerId: 'me', openToOffers: true, photoCount: 2, imageRefs: urls, publishKey: 'pk_abcdef123456'));
      expect(seen.headers['idempotency-key'], 'pk_abcdef123456');
      expect((jsonDecode(seen.body) as Map)['image_refs'], urls);
      expect(dto.toListing(now: DateTime.utc(2026, 12, 10)).imageUrls, urls);
    });
  });

  test('Cloudinary photos are delivered resized; other URLs are untouched', () {
    expect(CloudinaryUrls.display('https://res.cloudinary.com/demo/image/upload/v1/iterra/listings/ph_a.jpg'),
        'https://res.cloudinary.com/demo/image/upload/f_auto,q_auto,c_limit,w_1080/v1/iterra/listings/ph_a.jpg');
    expect(CloudinaryUrls.display('https://res.cloudinary.com/demo/image/upload/w_200/v1/a.jpg'), 'https://res.cloudinary.com/demo/image/upload/w_200/v1/a.jpg');
    expect(CloudinaryUrls.display('https://example.com/a.jpg'), 'https://example.com/a.jpg');
  });
}

/// The real SQLite store, whose writes can be made to fail (disk full,
/// database locked).
class _FlakyDraftStore extends DraftLocalDataSource {
  _FlakyDraftStore(super.database);

  bool failSaves = false;

  @override
  Future<void> save(SavedDraft draft, {int? owner}) async {
    if (failSaves) throw const FileSystemException('disk full');
    return super.save(draft, owner: owner);
  }
}
