import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'photo_issue.dart';

/// Lets the user choose photos from the device gallery.
abstract interface class PhotoPicker {
  /// Opens the gallery for up to [limit] photos. Returns the chosen files'
  /// paths (already resized and compressed), or an empty list when the user
  /// cancelled. Throws a [PhotoException] when the gallery cannot be used.
  Future<List<String>> pick({required int limit});
}

/// [PhotoPicker] on top of the `image_picker` plugin. On Android 13+ it
/// opens the system Photo Picker, which needs no storage permission; older
/// versions use the system file chooser (no permission either).
class DevicePhotoPicker implements PhotoPicker {
  DevicePhotoPicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<List<String>> pick({required int limit}) async {
    if (limit < 1) return const [];
    try {
      final files = await _picker.pickMultiImage(
        limit: limit,
        // The existing "compress on the phone" step: the picker re-encodes
        // the photo at this size and quality before we ever read it.
        maxWidth: PhotoLimits.maxDimension,
        maxHeight: PhotoLimits.maxDimension,
        imageQuality: PhotoLimits.jpegQuality,
        requestFullMetadata: false,
      );
      return [for (final f in files) f.path];
    } on PlatformException catch (e) {
      final code = e.code.toLowerCase();
      final denied = code.contains('denied') || code.contains('access') || code.contains('permission');
      throw PhotoException(denied ? PhotoIssue.permissionDenied : PhotoIssue.pickFailed, '${e.code}: ${e.message}');
    }
  }
}
