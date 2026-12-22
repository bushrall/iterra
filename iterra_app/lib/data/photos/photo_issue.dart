/// Why a photo could not be added, uploaded or used. The sell screens pick a
/// localised message from it.
enum PhotoIssue {
  /// The system refused access to the photos.
  permissionDenied,

  /// The gallery could not be opened or returned an error.
  pickFailed,

  /// The file is not a JPEG, PNG or WebP image.
  unsupportedType,

  /// The file is larger than the upload limit, even after compression.
  tooLarge,

  /// The file could not be read or copied.
  unreadable,

  /// More photos were chosen than free slots; the extra ones were left out.
  tooMany,

  /// A photo saved with the draft is no longer on the phone.
  missingFile,
}

/// A photo-specific failure carrying its [issue].
class PhotoException implements Exception {
  const PhotoException(this.issue, [this.detail = '']);
  final PhotoIssue issue;

  /// Technical detail for logs and tests.
  final String detail;

  @override
  String toString() => 'PhotoException(${issue.name}): $detail';
}

/// Same limits as the backend (`ITERRA_UPLOAD_MAX_IMAGE_BYTES`, formats
/// accepted by POST /uploads/images).
abstract final class PhotoLimits {
  /// 5 MB. Photos are resized and compressed by the picker first, so a
  /// normal photo is far below this (typically 200 to 600 KB).
  static const maxBytes = 5 * 1024 * 1024;

  /// Longest side, in pixels, the picker resizes photos to.
  static const maxDimension = 1600.0;

  /// JPEG quality the picker re-encodes photos with.
  static const jpegQuality = 82;

  /// 'jpg', 'png' or 'webp' from the first bytes of a file, else null.
  /// The content decides, not the file name.
  static String? sniffExtension(List<int> head) {
    bool starts(List<int> sig, [int at = 0]) {
      if (head.length < at + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (head[at + i] != sig[i]) return false;
      }
      return true;
    }

    if (starts(const [0xFF, 0xD8, 0xFF])) return 'jpg';
    if (starts(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) return 'png';
    if (starts(const [0x52, 0x49, 0x46, 0x46]) && starts(const [0x57, 0x45, 0x42, 0x50], 8)) return 'webp';
    return null;
  }
}
