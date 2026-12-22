import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'photo_issue.dart';

/// A photo copied into the app's own storage.
class StoredPhotoFile {
  const StoredPhotoFile({required this.id, required this.path, required this.bytes});

  /// Random id, also used as the Cloudinary public id of the upload.
  final String id;
  final String path;
  final int bytes;
}

/// Keeps draft photos on the phone. Picked files live in a cache folder the
/// system may empty at any time, so each one is checked and copied into the
/// app's documents folder (`draft_photos/`), where it stays until no draft
/// refers to it.
abstract interface class PhotoFileStore {
  /// Checks the file at [sourcePath] (type from its content, size) and
  /// copies it in. Throws a [PhotoException] when it cannot be used.
  Future<StoredPhotoFile> importPhoto(String sourcePath);

  /// Whether the photo at [path] is still on the phone.
  Future<bool> exists(String path);

  /// Whether [path] has the same content as one of [others].
  Future<bool> isDuplicate(String path, Iterable<String> others);

  /// Deletes every stored photo whose path is not in [keep]. Returns how
  /// many were deleted. Never throws.
  Future<int> deleteUnreferenced(Set<String> keep);
}

class DevicePhotoFileStore implements PhotoFileStore {
  /// [directory] is for tests; the app uses `<documents>/draft_photos`.
  DevicePhotoFileStore({Future<Directory> Function()? directory, Random? random})
      : _directory = directory ?? _defaultDirectory,
        _random = random ?? Random.secure();

  static const folderName = 'draft_photos';

  final Future<Directory> Function() _directory;
  final Random _random;

  static Future<Directory> _defaultDirectory() async =>
      Directory(p.join((await getApplicationDocumentsDirectory()).path, folderName));

  Future<Directory> _dir() async {
    final d = await _directory();
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  String _newId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final r = List.generate(20, (_) => chars[_random.nextInt(chars.length)]).join();
    return 'ph_$r';
  }

  @override
  Future<StoredPhotoFile> importPhoto(String sourcePath) async {
    final source = File(sourcePath);
    final int length;
    final List<int> head;
    try {
      if (!await source.exists()) throw const PhotoException(PhotoIssue.unreadable, 'picked file is gone');
      length = await source.length();
      final raf = await source.open();
      try {
        head = await raf.read(16);
      } finally {
        await raf.close();
      }
    } on FileSystemException catch (e) {
      throw PhotoException(PhotoIssue.unreadable, e.message);
    }
    if (length == 0) throw const PhotoException(PhotoIssue.unreadable, 'empty file');
    final ext = PhotoLimits.sniffExtension(head);
    if (ext == null) throw PhotoException(PhotoIssue.unsupportedType, p.basename(sourcePath));
    if (length > PhotoLimits.maxBytes) throw PhotoException(PhotoIssue.tooLarge, '$length bytes');
    try {
      final id = _newId();
      final target = p.join((await _dir()).path, '$id.$ext');
      await source.copy(target);
      return StoredPhotoFile(id: id, path: target, bytes: length);
    } on FileSystemException catch (e) {
      throw PhotoException(PhotoIssue.unreadable, e.message);
    }
  }

  @override
  Future<bool> exists(String path) async {
    try {
      return await File(path).exists();
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<bool> isDuplicate(String path, Iterable<String> others) async {
    try {
      final file = File(path);
      final length = await file.length();
      List<int>? bytes;
      for (final o in others) {
        if (o == path) continue;
        final other = File(o);
        if (!await other.exists() || await other.length() != length) continue;
        bytes ??= await file.readAsBytes();
        if (listEquals(bytes, await other.readAsBytes())) return true;
      }
    } on FileSystemException {
      // Unreadable: not reported as a duplicate.
    }
    return false;
  }

  @override
  Future<int> deleteUnreferenced(Set<String> keep) async {
    var deleted = 0;
    try {
      final dir = await _directory();
      if (!await dir.exists()) return 0;
      final keepNormalized = {for (final k in keep) p.normalize(k)};
      await for (final e in dir.list(followLinks: false)) {
        if (e is File && !keepNormalized.contains(p.normalize(e.path))) {
          try {
            await e.delete();
            deleted++;
          } on FileSystemException {
            // In use or already gone: try again next time.
          }
        }
      }
    } catch (e) {
      debugPrint('Iterra: could not clean draft photos: $e');
    }
    return deleted;
  }
}
