import 'dart:async';

import 'package:iterra/data/photos/photo_file_store.dart';
import 'package:iterra/data/photos/photo_issue.dart';
import 'package:iterra/data/photos/photo_picker.dart';
import 'package:iterra/data/photos/photo_services.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/data/remote/image_upload_api.dart';

/// A tiny valid-looking JPEG / PNG header followed by [fill] bytes.
List<int> jpegBytes([int fill = 2000, int seed = 0]) => [0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(fill, seed & 0xFF)];
List<int> pngBytes([int fill = 2000]) => [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...List.filled(fill, 1)];

/// The gallery: each [pick] returns the next queued answer (a list of
/// paths, or an exception to throw). An empty list means "cancelled".
class FakePhotoPicker implements PhotoPicker {
  final List<Object> answers = [];
  final List<int> limits = [];

  void willReturn(List<String> paths) => answers.add(paths);
  void willThrow(Object error) => answers.add(error);

  @override
  Future<List<String>> pick({required int limit}) async {
    limits.add(limit);
    if (answers.isEmpty) return const [];
    final a = answers.removeAt(0);
    if (a is List<String>) return a;
    throw a;
  }
}

/// Photo storage in memory, with the same checks as the device one
/// (content type from the first bytes, 5 MB limit). [sources] are the
/// files "in the gallery"; [stored] the copies kept by the app.
class MemoryPhotoFileStore implements PhotoFileStore {
  final Map<String, List<int>> sources = {};
  final Map<String, List<int>> stored = {};
  int _next = 0;

  @override
  Future<StoredPhotoFile> importPhoto(String sourcePath) async {
    final bytes = sources[sourcePath];
    if (bytes == null || bytes.isEmpty) throw PhotoException(PhotoIssue.unreadable, sourcePath);
    final ext = PhotoLimits.sniffExtension(bytes.take(16).toList());
    if (ext == null) throw PhotoException(PhotoIssue.unsupportedType, sourcePath);
    if (bytes.length > PhotoLimits.maxBytes) throw PhotoException(PhotoIssue.tooLarge, sourcePath);
    final id = 'ph_test${(_next++).toString().padLeft(8, '0')}';
    final path = '/app/draft_photos/$id.$ext';
    stored[path] = bytes;
    return StoredPhotoFile(id: id, path: path, bytes: bytes.length);
  }

  @override
  Future<bool> exists(String path) async => stored.containsKey(path);

  @override
  Future<bool> isDuplicate(String path, Iterable<String> others) async {
    final mine = stored[path];
    if (mine == null) return false;
    for (final o in others) {
      final b = stored[o];
      if (o != path && b != null && b.length == mine.length && _same(b, mine)) return true;
    }
    return false;
  }

  static bool _same(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Future<int> deleteUnreferenced(Set<String> keep) async {
    final gone = stored.keys.where((k) => !keep.contains(k)).toList();
    for (final k in gone) {
      stored.remove(k);
    }
    return gone.length;
  }
}

/// The backend's upload endpoint (and Cloudinary behind it). The same
/// photo id returns the same image, like Cloudinary with overwrite=false.
class FakeImageUploadApi implements ImageUploadApi {
  FakeImageUploadApi({this.exists});

  /// Checks that the file is still on the phone (the real one reads it).
  final Future<bool> Function(String path)? exists;

  /// Makes every upload fail with this error.
  Object? failWith;

  /// Makes only the upload number [failAtCall] (1-based) fail.
  int? failAtCall;
  int calls = 0;

  /// How long each upload takes.
  Duration delay = Duration.zero;

  /// Called at the very start of each upload (1-based call number), before
  /// anything is "sent": lets a test look at what is on disk at that moment.
  void Function(int call)? onCallStart;

  /// Upload number [hangAtCall] never answers (the app is killed while it
  /// is running). It is not counted as stored.
  int? hangAtCall;
  final List<String> uploadedIds = [];
  final Map<String, UploadedImage> _byId = {};
  bool closed = false;

  static String urlFor(String photoId) => 'https://res.cloudinary.com/demo/image/upload/v1/iterra/listings/$photoId.jpg';

  /// Distinct images stored on "Cloudinary".
  int get storedImages => _byId.length;

  @override
  Future<UploadedImage> upload(String path, {required String photoId, void Function(double sent)? onProgress}) async {
    calls++;
    onCallStart?.call(calls);
    if (hangAtCall == calls) return Completer<UploadedImage>().future;
    if (exists != null && !await exists!(path)) throw PhotoException(PhotoIssue.missingFile, path);
    if (failWith case final e?) throw e;
    if (failAtCall == calls) throw const ApiException(ApiErrorKind.network, 'connection reset');
    onProgress?.call(.5);
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    onProgress?.call(1);
    uploadedIds.add(photoId);
    return _byId[photoId] ??= UploadedImage(secureUrl: urlFor(photoId), publicId: 'iterra/listings/$photoId');
  }

  @override
  void close() => closed = true;
}

/// All three fakes, wired together.
class FakePhotos {
  FakePhotos() {
    uploader = FakeImageUploadApi(exists: files.exists);
  }

  final picker = FakePhotoPicker();
  final files = MemoryPhotoFileStore();
  late final FakeImageUploadApi uploader;

  PhotoServices get services => PhotoServices(picker: picker, files: files, uploader: uploader);

  /// Puts a photo "in the gallery" and returns its path.
  String galleryPhoto(String name, {List<int>? bytes, int seed = 0}) {
    final path = '/gallery/$name';
    files.sources[path] = bytes ?? jpegBytes(2000 + seed, seed);
    return path;
  }
}
