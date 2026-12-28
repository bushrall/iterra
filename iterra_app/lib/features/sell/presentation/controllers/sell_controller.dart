import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/app_clock.dart';
import '../../../../core/l10n/localized_text.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/local/draft_local_data_source.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/listing_draft.dart';
import '../../../../data/models/new_listing.dart';
import '../../../../data/models/reference_data.dart';
import '../../../../data/models/variant.dart';
import '../../../../data/photos/photo_issue.dart';
import '../../../../data/photos/photo_services.dart';
import '../../../../data/reference/category_catalog.dart';
import '../../../../data/repositories/activity_repository.dart';
import '../../../../data/repositories/draft_sync.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../listings/logic/listing_state.dart';
import '../../domain/sell_form_config.dart';

enum UploadPhase { uploading, waitingForNetwork, failed, done }

/// Sends a finished draft to the backend (in the app: ListingCubit.publish).
typedef ListingPublisher = Future<PublishResult> Function(NewListing listing);

/// One photo in the background upload queue.
class UploadItem {
  UploadItem(this.originalMb, this.compressedKb, {this.photo});
  final double originalMb;
  final int compressedKb;

  /// The real photo behind this item (null for simulated photos).
  final DraftPhoto? photo;
  double progress = 0;
  bool failed = false;
}

/// The sell flow: draft editing, photo compression, autosave, publishing
/// with a simulated background upload queue (with offline + retry states).
///
/// Photos stay on the phone in this phase, so their upload is still
/// simulated. When a [publisher] is given (the app wires ListingCubit.publish),
/// the finished listing is stored by the backend; a refused or failed request
/// puts the flow in the existing "failed, retry" state. Without a publisher
/// the listing is only added to the in-memory catalogue (tests, previews).
///
/// When a [draftStore] is given (the app passes the SQLite one), saved
/// drafts are written to the phone and read back by [loadSavedDrafts] at
/// start-up, so they survive closing the app. A draft whose publication
/// is waiting for the network or failed is kept there too (marked
/// "upload failed") until it is published. Without a store, drafts live
/// in memory only, as before.
///
/// The open form is saved the same way a moment after each change, so that a
/// phone call or a crash loses nothing. With a [DraftSync] (the live app) the
/// drafts belong to the account signed in ([useAccount]) and are also kept by
/// the backend, without their photos.
///
/// When [photos] are given (the app passes [PhotoServices.device]), photos
/// are real: Add opens the gallery, each photo is copied into the app's
/// storage and saved with the draft, and publishing uploads every photo
/// that is not uploaded yet (through the backend, to Cloudinary), then
/// publishes the listing with their secure URLs. Uploaded URLs and a
/// publish key are kept with the draft, so a retry after a failure or a
/// restart never uploads a photo twice or creates the listing twice.
/// Without [photos] the simulated photos and upload queue stay as before.
class SellController extends ChangeNotifier {
  SellController(this._listings, this._activity, {Random? random, this._publisher, this._draftStore, this._photos, this._wilayaId, this._draftSync}) : _random = random ?? Random(7);

  final ListingRepository _listings;
  final ActivityRepository _activity;
  final Random _random;
  final ListingPublisher? _publisher;
  final DraftLocalDataSource? _draftStore;
  final PhotoServices? _photos;
  final DraftSync? _draftSync;

  /// The account the drafts belong to. Null: nobody is signed in, or the demo.
  int? _owner;

  /// The seller's wilaya, from their profile. Null: Alger, as in the demo.
  final String Function()? _wilayaId;

  /// A refusal the app can repair by itself was already repaired once
  /// during this publication.
  bool _repaired = false;
  Future<void> _draftWrites = Future.value();
  bool _draftsLoaded = false;
  bool _publishUnseen = false;
  bool _picking = false;
  int _uploadRun = 0;
  String? _publishKey;
  PhotoIssue? _photoUploadIssue;
  bool _draftNotSaved = false;
  Object? _draftStoreError;
  final List<Timer> _timers = [];
  bool _disposed = false;
  ApiErrorKind? _publishError;

  ListingDraft? _draft;
  List<UploadItem> _queue = [];
  UploadPhase _phase = UploadPhase.done;
  String? _publishedId;
  String? _resumedDraftId;

  /// The saved draft as it was when the form opened it.
  SavedDraft? _original;
  bool _autosaved = false;
  Timer? _autosaveTimer;
  static const _autosaveAfter = Duration(milliseconds: 800);
  int _publishedNo = 252;

  ListingDraft? get draft => _draft;
  List<SavedDraft> get savedDrafts => List.unmodifiable(_activity.drafts);
  List<UploadItem> get queue => List.unmodifiable(_queue);
  UploadPhase get phase => _phase;
  String? get publishedListingId => _publishedId;
  int get publishedCatalogueNo => _publishedNo;
  int get nextCatalogueNo => _listings.nextCatalogueNo;

  /// Why the backend did not store the listing, after a failed publish.
  /// Null while uploading, after success, or when photos failed instead.
  ApiErrorKind? get publishError => _publishError;

  /// The last error from the local draft database, or null.
  Object? get draftStoreError => _draftStoreError;

  /// True once after a publication succeeded, until a screen takes it.
  /// Lets the upload screen open "Published" even when the publication
  /// finished before the screen was shown (a fast upload or a retry).
  bool takeUnseenPublish() {
    final v = _publishUnseen;
    _publishUnseen = false;
    return v;
  }

  /// True when photos come from the gallery and are really uploaded.
  bool get usesRealPhotos => _photos != null;

  /// True while the gallery is open.
  bool get isPicking => _picking;

  /// After a failed publish: why a photo could not be uploaded (refused by
  /// the server, or no longer on the phone). Null for network failures.
  PhotoIssue? get photoUploadIssue => _photoUploadIssue;

  /// After a failed publish: the draft (or an uploaded photo's URL) could
  /// not be written to the phone's database, so the upload was stopped
  /// before going further. Retrying writes it again first.
  bool get draftNotSaved => _draftNotSaved;

  /// True when the form holds a photo that is neither uploaded nor on the
  /// phone any more: the user must remove it before publishing.
  bool get hasLostPhotos => _draft?.photos.any((p) => p.isLost) ?? false;

  /// Replaces the drafts in memory with the ones saved on the phone.
  /// Does nothing without a draft store. If the database cannot be read,
  /// the drafts in memory are kept and [draftStoreError] is set.
  Future<void> loadSavedDrafts() async {
    final store = _draftStore;
    if (store == null) return;
    try {
      late List<SavedDraft> saved;
      late Future<void> writes;
      do {
        writes = _draftWrites;
        await writes;
        saved = await store.getAll(owner: _owner);
      } while (!identical(writes, _draftWrites)); // changed while it was read
      if (_disposed) return;
      _activity.drafts
        ..clear()
        ..addAll(saved);
      _draftStoreError = null;
      _draftsLoaded = true;
      unawaited(_sweepPhotoFiles());
    } catch (e) {
      _draftStoreError = e;
      debugPrint('Iterra: could not read saved drafts: $e');
    }
    if (!_disposed) notifyListeners();
  }

  /// Shows the drafts of [account] from now on. Those written before anybody
  /// signed in become theirs.
  Future<void> useAccount(int? account) async {
    if (_draftSync == null || account == _owner) return;
    autosaveNow();
    if (account != null && _owner != account) {
      final hadForm = _draft != null && _lastOwner != null && _lastOwner != account;
      if (hadForm) _close();
      _lastOwner = account;
      _owner = account;
      _writeDraft((store) => store.adopt(account));
    } else {
      _owner = account;
    }
    await loadSavedDrafts();
    await syncDrafts();
  }

  /// Who was signed in last: their open form is not for the next person.
  int? _lastOwner;

  /// Sends the drafts to the account and fetches those of its other phones.
  Future<void> syncDrafts() async {
    final (sync, owner) = (_draftSync, _owner);
    if (sync == null || owner == null || _disposed) return;
    await _draftWrites;
    final changed = await sync.run(owner, open: _draft == null ? null : _resumedDraftId);
    if (changed && !_disposed && owner == _owner) await loadSavedDrafts();
  }

  /// Completes when every draft write started so far has finished
  /// (written, or failed and logged). Never throws.
  Future<void> flushDraftWrites() => _draftWrites;

  /// Queues a database write. Writes run one after the other, in the
  /// order the user made the changes; a failure is logged and kept in
  /// [draftStoreError] but never breaks the form. The returned future
  /// completes once this write is on disk (true) or has failed (false);
  /// it never throws. Callers that do not need to wait may ignore it.
  Future<bool> _writeDraft(Future<void> Function(DraftLocalDataSource store) op) {
    final store = _draftStore;
    if (store == null) return Future.value(true);
    final Future<bool> done = _draftWrites.then((_) => op(store)).then((_) {
      _draftStoreError = null;
      return true;
    }, onError: (Object e) {
      _draftStoreError = e;
      debugPrint('Iterra: could not save drafts on the phone: $e');
      return false;
    });
    _draftWrites = done;
    return done;
  }

  /// Puts [saved] in the dashboard list (in place when it is already
  /// there, on top otherwise) and on the phone. The future tells whether
  /// the write reached the database (see [_writeDraft]).
  Future<bool> _keepSaved(SavedDraft saved) {
    final at = _activity.drafts.indexWhere((x) => x.id == saved.id);
    if (at < 0) {
      _activity.drafts.insert(0, saved);
    } else {
      _activity.drafts[at] = saved;
    }
    final owner = _owner;
    return _writeDraft((store) => store.save(saved, owner: owner));
  }

  /// Removes the saved draft [id] from the list and from the phone.
  void _forgetSaved(String id) {
    _activity.drafts.removeWhere((x) => x.id == id);
    _writeDraft((store) => store.delete(id));
    unawaited(_sweepPhotoFiles());
    unawaited(syncDrafts());
  }

  /// Deletes photo files that no saved draft and not the open form refer
  /// to (photos removed, drafts deleted or published). Runs only once the
  /// saved drafts were read successfully, after pending writes, and never
  /// while the gallery is importing photos: a file is never deleted while
  /// a draft still refers to it.
  Future<void> _sweepPhotoFiles() async {
    final photos = _photos;
    if (photos == null || !_draftsLoaded) return;
    await _draftWrites;
    // Also those of the other accounts used on this phone.
    final saved = await _draftStore?.photoPaths();
    if (_disposed || _picking || _draftStoreError != null) return;
    final keep = <String>{
      ...?saved,
      for (final d in _activity.drafts)
        for (final p in d.photos) p.localPath,
      for (final p in _draft?.photos ?? const <DraftPhoto>[]) ?p.localPath,
    };
    final deleted = await photos.files.deleteUnreferenced(keep);
    if (deleted > 0) debugPrint('Iterra: deleted $deleted unused draft photo(s)');
  }

  /// A new random publish key (Idempotency-Key header).
  static String _newPublishKey() {
    final r = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return 'pk_${List.generate(24, (_) => chars[r.nextInt(chars.length)]).join()}';
  }

  static String _newDraftId() => 'd${DateTime.now().microsecondsSinceEpoch}';

  /// The form could not be published (offline, or the upload or the
  /// server failed): keep it as an "upload failed" draft so it is not lost
  /// if the app is closed. Publishing it later removes it.
  /// The future completes once the draft is written to the phone (true)
  /// or the write failed (false); the real upload waits for it.
  Future<bool> _keepUnpublishedDraft() {
    final d = _draft;
    if (d == null) return Future.value(false);
    final id = _resumedDraftId ??= _newDraftId();
    return _keepSaved(SavedDraft.fromDraft(id, d, uploadFailed: true, publishKey: _publishKey));
  }

  /// Starts a new draft for [categoryId]: with real photos it starts
  /// empty; with simulated photos one cover photo is already in.
  void startDraft(String categoryId) {
    autosaveNow();
    _close();
    _draft = ListingDraft(
      categoryId: categoryId,
      photos: usesRealPhotos ? [] : [DraftPhoto(variant: 0, originalMb: 4.2, compressedKb: 380)],
      savedAt: Formatters.clock(AppClock.now()),
    );
    notifyListeners();
  }

  /// Forgets the open form.
  void _close() {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    _autosaved = false;
    _original = null;
    _resumedDraftId = null;
    _publishKey = null;
    _draft = null;
  }

  ListingDraft get _d {
    if (_draft == null) startDraft('clothing');
    return _draft!;
  }

  /// Adds a photo; it compresses for a moment, then is ready. The third photo
  /// in a row is a near-duplicate of the previous one, to show the warning.
  /// With real photos this opens the gallery instead (see [pickPhotos]).
  void addPhoto() {
    if (usesRealPhotos) {
      unawaited(pickPhotos());
      return;
    }
    final d = _d;
    if (d.photos.length >= SellFormConfig.maxPhotos) return;
    final dup = d.photos.length >= 2 && !d.duplicateShown;
    final photo = DraftPhoto(
      variant: dup ? d.photos.last.variant : d.photos.length % 3,
      originalMb: 3.6 + _random.nextInt(10) / 10,
      compressedKb: 300 + _random.nextInt(120),
      state: PhotoState.compressing,
    );
    d.photos.add(photo);
    if (dup) {
      d.duplicateWarning = true;
      d.duplicateShown = true;
    }
    _touch();
    _after(const Duration(milliseconds: 900), () => photo.state = PhotoState.done);
  }

  /// Opens the gallery for the free slots and adds the chosen photos (each
  /// checked and copied into the app's storage). Returns why some photos
  /// were not added, or null (all added, or the user cancelled).
  Future<PhotoIssue?> pickPhotos() async {
    final photos = _photos;
    if (photos == null) {
      addPhoto();
      return null;
    }
    if (_picking) return null;
    final d = _d;
    final room = SellFormConfig.maxPhotos - d.photos.length;
    if (room <= 0) return PhotoIssue.tooMany;
    _picking = true;
    notifyListeners();
    PhotoIssue? issue;
    try {
      final picked = await photos.picker.pick(limit: room);
      for (final path in picked) {
        if (_disposed || !identical(d, _draft)) return null;
        if (d.photos.length >= SellFormConfig.maxPhotos) {
          issue ??= PhotoIssue.tooMany;
          break;
        }
        try {
          final stored = await photos.files.importPhoto(path);
          if (_disposed || !identical(d, _draft)) return null;
          final dup = await photos.files.isDuplicate(stored.path, [for (final p in d.photos) ?p.localPath]);
          if (_disposed || !identical(d, _draft)) return null;
          d.photos.add(DraftPhoto(
            variant: d.photos.length % 3,
            originalMb: stored.bytes / (1024 * 1024),
            compressedKb: (stored.bytes / 1024).round(),
            id: stored.id,
            localPath: stored.path,
          ));
          if (dup && !d.duplicateShown) {
            d.duplicateWarning = true;
            d.duplicateShown = true;
          }
        } on PhotoException catch (e) {
          debugPrint('Iterra: photo not added: $e');
          issue ??= e.issue;
        }
      }
    } on PhotoException catch (e) {
      debugPrint('Iterra: gallery failed: $e');
      issue = e.issue;
    } catch (e) {
      debugPrint('Iterra: gallery failed: $e');
      issue = PhotoIssue.pickFailed;
    } finally {
      _picking = false;
    }
    if (!_disposed && identical(d, _draft)) _touch();
    return issue;
  }

  /// Checks that the photos of the open form are still on the phone and
  /// marks the missing ones (they can be removed and picked again).
  Future<void> checkPhotoFiles() async {
    final photos = _photos;
    final d = _draft;
    if (photos == null || d == null) return;
    var changed = false;
    for (final p in List.of(d.photos)) {
      final path = p.localPath;
      if (path == null) continue;
      final missing = !await photos.files.exists(path);
      if (_disposed) return;
      if (missing != p.missing) {
        p.missing = missing;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// Removes the photo at [index] from the form. Its file is kept while a
  /// saved draft still refers to it, and deleted once none does.
  void removePhoto(int index) {
    final d = _d;
    if (index < 0 || index >= d.photos.length) return;
    d.photos.removeAt(index);
    _touch();
  }

  void resolveDuplicate({required bool remove}) {
    final d = _d;
    if (remove && d.photos.isNotEmpty) d.photos.removeLast();
    d.duplicateWarning = false;
    _touch();
  }

  void setTitle(String v) => _set(() => _d.title = v);
  void setDescription(String v) => _set(() => _d.description = v);
  void setPrice(String v) => _set(() => _d.price = v.replaceAll(RegExp(r'\D'), ''));
  void setQuantity(String v) => _set(() => _d.quantity = v);
  void setVariants(List<DraftVariant> v) => _set(() => _d.variants = v);
  void setWilaya(String id) => _set(() => _d.wilayaId = id);
  void setField(String key, String v) => _set(() => _d.fieldValues[key] = v);

  /// Replaces the category details (section and attributes) of the draft.
  void setDetails(CategoryDetails details) => _set(() {
        _d.chipValues.clear();
        _d.fieldValues
          ..clear()
          ..addAll(details.values);
        final section = details.subcategoryId;
        if (section != null) _d.fieldValues[CategoryCatalog.sectionKey] = section;
        if (_d.variants.isNotEmpty) _d.variants = CategoryCatalog.variantsFor(_d.categoryId, section, _d.variants);
      });
  void setCondition(ItemCondition c) => _set(() => _d.condition = c);
  void toggleOffers() => _set(() => _d.openToOffers = !_d.openToOffers);

  void _set(VoidCallback f) {
    f();
    _touch();
  }

  /// Autosave: the time shown in the form, and the draft on the phone.
  void _touch() {
    _d.savedAt = Formatters.clock(AppClock.now());
    if (_draftStore != null) {
      _autosaveTimer?.cancel();
      _autosaveTimer = Timer(_autosaveAfter, autosaveNow);
    }
    notifyListeners();
  }

  /// Writes what is waiting to be saved (the app goes to the background, the
  /// form closes).
  void autosaveNow() {
    if (_autosaveTimer == null) return;
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    final d = _draft;
    // While it is being published, the upload saves it.
    if (d == null || _phase == UploadPhase.uploading || (_resumedDraftId == null && d.isEmpty)) return;
    _autosaved = true;
    _keepSaved(SavedDraft.fromDraft(_resumedDraftId ??= _newDraftId(), d, publishKey: _publishKey));
  }

  /// Saves the draft to the dashboard (and the phone) and clears the form.
  /// A resumed draft is updated in place; a new one goes on top.
  void saveDraft() {
    final d = _draft;
    if (d == null) return;
    _keepSaved(SavedDraft.fromDraft(_resumedDraftId ?? _newDraftId(), d, publishKey: _publishKey));
    _close();
    notifyListeners();
    unawaited(_sweepPhotoFiles());
    unawaited(syncDrafts());
  }

  /// Leaves the form without its changes: a new draft is gone, a saved one is
  /// again what it was.
  void discardDraft() {
    final (id, original) = (_resumedDraftId, _original);
    if (_autosaved && id != null) original == null ? _forgetSaved(id) : _keepSaved(original);
    _close();
    notifyListeners();
    unawaited(_sweepPhotoFiles());
  }

  /// Photos of the open draft that stayed on another phone.
  int get photosElsewhere => _original?.photosElsewhere ?? 0;

  /// Whether leaving now would lose or change something.
  bool get hasChanges => _autosaved || _autosaveTimer != null;

  void deleteDraft(String id) {
    _forgetSaved(id);
    notifyListeners();
  }

  /// Starts the background upload of the current draft.
  /// [online] false keeps everything queued until the connection returns.
  void publish({required bool online, bool simulateFailure = false}) {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
    if (usesRealPhotos) {
      _publishReal(online: online);
      return;
    }
    final photos = _draft?.photos ?? [DraftPhoto(variant: 0, originalMb: 3.8, compressedKb: 320)];
    _queue = [for (final p in photos.take(3)) UploadItem(p.originalMb, p.compressedKb)];
    while (_queue.length < 3) {
      _queue.add(UploadItem(3.8 + _queue.length * .4, 320 + _queue.length * 40));
    }
    _phase = online ? UploadPhase.uploading : UploadPhase.waitingForNetwork;
    if (!online) _keepUnpublishedDraft();
    notifyListeners();
    if (online) _runUpload(failAtSecond: simulateFailure);
  }

  /// Re-opens a saved draft in the form with everything it contained.
  /// [title] is the draft title in the current language.
  void resumeDraft(SavedDraft saved, {String? title}) {
    autosaveNow();
    _close();
    final t = title ?? saved.title.en;
    final d = ListingDraft(
      categoryId: saved.categoryId,
      // Real photos come back from the saved draft; a draft saved with
      // simulated photos only (the demo drafts) has none to restore.
      photos: usesRealPhotos
          ? [for (var i = 0; i < saved.photos.length && i < SellFormConfig.maxPhotos; i++) DraftPhoto.saved(saved.photos[i], i)]
          : [for (var i = 0; i < saved.photoCount.clamp(1, SellFormConfig.maxPhotos); i++) DraftPhoto(variant: i % 3, originalMb: 3.8 + i * .4, compressedKb: 320 + i * 40)],
      savedAt: Formatters.clock(AppClock.now()),
    )
      ..title = t == '—' ? '' : t
      ..description = saved.description
      ..price = saved.price
      ..quantity = '${saved.quantity}'
      ..variants = [...saved.variants]
      ..wilayaId = saved.wilayaId
      ..condition = saved.condition
      ..openToOffers = saved.openToOffers
      // A draft with three photos or more already went through the duplicate check.
      ..duplicateShown = saved.photoCount >= 3;
    d.fieldValues.addAll(saved.fieldValues);
    d.chipValues.addAll(saved.chipValues);
    _draft = d;
    _original = saved;
    _resumedDraftId = saved.id;
    _publishKey = saved.publishKey;
    notifyListeners();
    unawaited(checkPhotoFiles());
  }

  /// How far the sample failed upload got: photo 1 done, photo 2 stopped at
  /// 64 %, photo 3 waiting. Shared by Home's "Finish your listing" widget and
  /// the upload screen so both show the same thing.
  static const failedUploadProgress = [1.0, .64, 0.0];
  static int get failedUploadDone => failedUploadProgress.where((p) => p >= 1).length;
  static double get failedUploadOverall => failedUploadProgress.reduce((a, b) => a + b) / failedUploadProgress.length;

  /// Shows the failed upload of [saved] (the "Finish your listing" widget).
  void showFailedUpload([SavedDraft? saved, String? title]) {
    if (saved != null) resumeDraft(saved, title: title);
    _publishError = null;
    if (usesRealPhotos) {
      // The real state: uploaded photos done, the others waiting.
      _photoUploadIssue = null;
      _draftNotSaved = false;
      _queue = _realQueue(_draft?.photos ?? const []);
      _phase = UploadPhase.failed;
      notifyListeners();
      return;
    }
    _queue = [
      for (var i = 0; i < failedUploadProgress.length; i++)
        UploadItem(3.8 + i * .4, 320 + i * 40)
          ..progress = failedUploadProgress[i]
          ..failed = failedUploadProgress[i] > 0 && failedUploadProgress[i] < 1,
    ];
    _phase = UploadPhase.failed;
    notifyListeners();
  }

  void retry() {
    if (usesRealPhotos) {
      if (_phase == UploadPhase.uploading) return;
      _repaired = false;
      _publishError = null;
      _photoUploadIssue = null;
      _draftNotSaved = false;
      for (final q in _queue) {
        q.failed = false;
      }
      _phase = UploadPhase.uploading;
      notifyListeners();
      unawaited(_runRealUpload());
      return;
    }
    _publishError = null;
    for (final q in _queue) {
      q.failed = false;
    }
    _phase = UploadPhase.uploading;
    notifyListeners();
    _runUpload();
  }

  /// The network came back while items were waiting.
  void resume() {
    if (_phase == UploadPhase.waitingForNetwork) retry();
  }

  void _runUpload({bool failAtSecond = false}) {
    _cancelTimers();
    final t = Timer.periodic(const Duration(milliseconds: 120), (t) {
      var allDone = true;
      for (var i = 0; i < _queue.length; i++) {
        final q = _queue[i];
        if (q.progress >= 1 || q.failed) continue;
        allDone = false;
        if (i > 0 && _queue[i - 1].progress < .35 && !_queue[i - 1].failed) break;
        q.progress = min(1, q.progress + .06 + _random.nextDouble() * .05);
        if (failAtSecond && i == 1 && q.progress >= .64) {
          q
            ..progress = .64
            ..failed = true;
          _phase = UploadPhase.failed;
          _keepUnpublishedDraft();
          t.cancel();
        }
      }
      if (allDone && _phase == UploadPhase.uploading) {
        t.cancel();
        _finishPublish();
      }
      notifyListeners();
    });
    _timers.add(t);
  }

  void _finishPublish() {
    final d = _draft;
    final publisher = _publisher;
    if (publisher != null && d != null) {
      unawaited(_publishToBackend(publisher, d));
      return;
    }
    _phase = UploadPhase.done;
    final no = _listings.nextCatalogueNo;
    final id = 'my$no';
    if (d != null) {
      final title = d.title.trim().isEmpty ? '—' : d.title.trim();
      final price = d.priceValue;
      final (lo, hi) = SellFormConfig.typicalRange(d.categoryId);
      _listings.add(Listing(
        id: id,
        catalogueNo: no,
        categoryId: d.categoryId,
        title: LocalizedText.all(title),
        subtitle: d.condition.label,
        price: price,
        condition: d.condition,
        wilayaId: d.wilayaId ?? _wilayaId?.call() ?? 'alger',
        distanceKm: 0,
        sellerId: UserRepository.meId,
        status: ListingStatus.active,
        description: LocalizedText.all(d.description.trim().isEmpty ? title : d.description.trim()),
        priceRange: PriceRange(lo, hi, 0),
        postedDaysAgo: 0,
        attributes: SellFormConfig.attributesOf(d),
        photoCount: d.photos.length,
        openToOffers: d.openToOffers,
        imageUrls: [for (final p in d.photos) ?p.remoteUrl],
      ));
      _publishedId = id;
      _publishedNo = no;
      _publishUnseen = true;
      if (_resumedDraftId != null) _forgetSaved(_resumedDraftId!);
      _published();
    }
    notifyListeners();
  }

  /// The form stays readable for the last screen, but is no draft any more.
  void _published() {
    final d = _draft;
    _close();
    _draft = d;
  }

  /// The listing the backend receives for draft [d].
  NewListing _toNewListing(ListingDraft d) {
    final title = d.title.trim().isEmpty ? '—' : d.title.trim();
    return NewListing(
      title: title,
      description: d.description.trim(),
      price: d.priceValue,
      categoryId: d.categoryId,
      condition: d.condition,
      wilayaId: d.wilayaId ?? _wilayaId?.call() ?? 'alger',
      sellerId: UserRepository.meId,
      openToOffers: d.openToOffers,
      quantity: d.quantityValue,
      // Zero: the seller does not have that one.
      variants: [for (final v in d.variants) if (v.quantity > 0) (choice: CategoryCatalog.choice(d.categoryId, v), quantity: v.quantity)],
      photoCount: usesRealPhotos ? d.photos.length : d.photos.length.clamp(1, SellFormConfig.maxPhotos),
      attributes: SellFormConfig.attributesOf(d),
      imageRefs: usesRealPhotos ? [for (final p in d.photos) p.remoteUrl!] : const [],
      publishKey: usesRealPhotos ? _publishKey : null,
    );
  }

  /// Photos are "uploaded"; the backend now stores the listing. The phase
  /// stays [UploadPhase.uploading] until it answers.
  Future<void> _publishToBackend(ListingPublisher publisher, ListingDraft d) async {
    _publishError = null;
    final result = await publisher(_toNewListing(d));
    if (_disposed) return;
    switch (result) {
      case PublishSuccess(:final listing):
        _phase = UploadPhase.done;
        _publishUnseen = true;
        _publishedId = listing.id;
        _publishedNo = listing.catalogueNo;
        if (_resumedDraftId != null) _forgetSaved(_resumedDraftId!);
        _published();
      case PublishFailure(:final code?) when !_repaired && _repair(d, code):
        _repaired = true;
        await _runRealUpload();
        return;
      case PublishFailure(:final kind):
        _phase = UploadPhase.failed;
        _publishError = kind;
        _keepUnpublishedDraft();
    }
    notifyListeners();
  }

  /// Prepares [d] for another attempt after a refusal that has nothing to do
  /// with what the seller wrote: the uploaded photos were cleaned up because
  /// the draft waited too long, or belong to another account used on this
  /// phone. False when [code] is something else.
  bool _repair(ListingDraft d, String code) {
    if (!usesRealPhotos) return false;
    switch (code) {
      case 'photo_expired' || 'invalid_photo':
        for (final p in d.photos) {
          p.forgetUpload();
        }
        _queue = _realQueue(d.photos);
      case 'publish_key_taken':
        _publishKey = _newPublishKey();
      default:
        return false;
    }
    return true;
  }

  // ---- Real photos: upload, then publish ---------------------------------

  List<UploadItem> _realQueue(List<DraftPhoto> photos) => [
        for (final p in photos) UploadItem(p.originalMb, p.compressedKb, photo: p)..progress = p.isUploaded ? 1 : 0,
      ];

  void _publishReal({required bool online}) {
    final d = _draft;
    if (d == null || _phase == UploadPhase.uploading) return;
    // One key per draft, kept with it until the listing is published.
    _publishKey ??= _newPublishKey();
    _repaired = false;
    _publishError = null;
    _photoUploadIssue = null;
    _draftNotSaved = false;
    _queue = _realQueue(d.photos);
    _phase = online ? UploadPhase.uploading : UploadPhase.waitingForNetwork;
    // Saved right away (photos, uploaded URLs, key), so closing the app or
    // a crash mid-upload never loses the listing or its photos. The upload
    // waits for this write before sending anything.
    final saved = _keepUnpublishedDraft();
    notifyListeners();
    if (online) unawaited(_runRealUpload(saved: saved));
  }

  /// Uploads the photos that are not uploaded yet, one after the other,
  /// saving each URL with the draft as soon as it is known; then publishes
  /// the listing with all the URLs. Any failure stops here and keeps the
  /// draft (phase [UploadPhase.failed]); nothing is published with a
  /// missing image.
  ///
  /// Nothing goes on the network before the draft is written to the
  /// phone ([saved], or a new write on retry), and each new URL is written
  /// before the next photo starts, so the app being killed at any moment
  /// never loses an uploaded URL or the publish key. If a write fails the
  /// upload stops ([draftNotSaved]) instead of going on as if the draft
  /// could be recovered.
  Future<void> _runRealUpload({Future<bool>? saved}) async {
    final d = _draft;
    final photos = _photos;
    if (d == null || photos == null) return;
    final run = ++_uploadRun;
    bool stale() => _disposed || run != _uploadRun || !identical(d, _draft);

    if (d.photos.isEmpty) {
      _failReal(null, PhotoIssue.missingFile);
      return;
    }
    if (_queue.length != d.photos.length) _queue = _realQueue(d.photos);
    final draftOnDisk = await (saved ?? _keepUnpublishedDraft());
    if (stale()) return;
    if (!draftOnDisk) {
      _failDraftNotSaved();
      return;
    }
    for (var i = 0; i < d.photos.length; i++) {
      final p = d.photos[i];
      final q = _queue[i];
      if (p.isUploaded) {
        q.progress = 1;
        continue;
      }
      if (!p.isReal) {
        q.failed = true;
        _failReal(null, PhotoIssue.missingFile);
        return;
      }
      try {
        final uploaded = await photos.uploader.upload(p.localPath!, photoId: p.id!, onProgress: (sent) {
          if (stale()) return;
          // The last share is the server's (Cloudinary) work.
          q.progress = min(.95, sent * .95);
          notifyListeners();
        });
        if (stale()) return;
        p
          ..remoteUrl = uploaded.secureUrl
          ..publicId = uploaded.publicId
          ..missing = false;
        q.progress = 1;
        notifyListeners();
        // The URL is on disk before anything else is sent.
        final urlOnDisk = await _keepUnpublishedDraft();
        if (stale()) return;
        if (!urlOnDisk) {
          _failDraftNotSaved();
          return;
        }
      } on PhotoException catch (e) {
        if (stale()) return;
        debugPrint('Iterra: photo ${i + 1} cannot be uploaded: $e');
        p.missing = e.issue == PhotoIssue.missingFile || p.missing;
        q.failed = true;
        _failReal(null, e.issue);
        return;
      } on ApiException catch (e) {
        if (stale()) return;
        debugPrint('Iterra: photo ${i + 1} upload failed: $e');
        if (e.code == 'photo_id_taken' && !_repaired) {
          // Uploaded before by another account used on this phone.
          _repaired = true;
          p.id = 'ph_${_newPublishKey().substring(3)}';
          return _runRealUpload();
        }
        q.failed = true;
        // A refused photo (type, size) is a photo problem; anything else
        // (no network, server or Cloudinary down) can simply be retried.
        final refused = e.kind == ApiErrorKind.invalidRequest && (e.statusCode == 413 || e.statusCode == 415);
        _failReal(null, refused ? PhotoIssue.unsupportedType : null);
        return;
      } catch (e) {
        if (stale()) return;
        debugPrint('Iterra: photo ${i + 1} upload failed: $e');
        q.failed = true;
        _failReal(null, null);
        return;
      }
    }
    if (stale()) return;
    final publisher = _publisher;
    if (publisher != null) {
      await _publishToBackend(publisher, d);
    } else {
      _finishPublish();
    }
    if (_phase == UploadPhase.done) unawaited(_sweepPhotoFiles());
  }

  /// The phone's database refused a write during the real upload: stop,
  /// and say so (the draft may not be recoverable after a restart).
  void _failDraftNotSaved() {
    _phase = UploadPhase.failed;
    _publishError = null;
    _photoUploadIssue = null;
    _draftNotSaved = true;
    final failed = _queue.where((q) => q.progress < 1);
    if (failed.isNotEmpty) failed.first.failed = true;
    notifyListeners();
  }

  void _failReal(ApiErrorKind? publishError, PhotoIssue? issue) {
    _phase = UploadPhase.failed;
    _publishError = publishError;
    _photoUploadIssue = issue;
    _keepUnpublishedDraft();
    notifyListeners();
  }

  void _after(Duration d, VoidCallback fn) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t);
      fn();
      notifyListeners();
    });
    _timers.add(t);
  }

  void _cancelTimers() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  @override
  void dispose() {
    autosaveNow();
    _disposed = true;
    _cancelTimers();
    super.dispose();
  }
}
