import '../../core/l10n/localized_text.dart';
import '../../core/utils/app_clock.dart';
import 'reference_data.dart';
import 'variant.dart';

enum PhotoState { compressing, done }

/// A photo in the sell form. Compression happens "on the phone" before upload.
///
/// A real photo (chosen in the gallery) has an [id] and a [localPath] in the
/// app's storage; once uploaded it also has its Cloudinary [remoteUrl]. A
/// photo without [localPath] is a simulated one (tests, screenshots).
class DraftPhoto {
  DraftPhoto({
    required this.variant,
    required this.originalMb,
    required this.compressedKb,
    this.state = PhotoState.done,
    this.id,
    this.localPath,
    this.remoteUrl,
    this.publicId,
  });

  /// A real photo restored from a saved draft.
  factory DraftPhoto.saved(SavedPhoto p, int index) => DraftPhoto(
        variant: index % 3,
        originalMb: p.sizeBytes / (1024 * 1024),
        compressedKb: (p.sizeBytes / 1024).round(),
        id: p.id,
        localPath: p.localPath,
        remoteUrl: p.remoteUrl,
        publicId: p.publicId,
      );

  final int variant;
  final double originalMb;
  final int compressedKb;
  PhotoState state;

  /// Identifies the photo on the backend: uploading it again under the same
  /// id does not store it twice.
  String? id;
  final String? localPath;

  /// Secure Cloudinary URL once the photo is uploaded (kept with the draft,
  /// so a retry does not upload it again).
  String? remoteUrl;
  String? publicId;

  /// The file at [localPath] was not found on the phone.
  bool missing = false;

  /// The backend no longer has the uploaded copy: upload it again.
  void forgetUpload() {
    remoteUrl = null;
    publicId = null;
  }

  bool get isReal => id != null && localPath != null;
  bool get isUploaded => remoteUrl != null;

  /// Not uploaded and no longer on the phone: it cannot be published.
  bool get isLost => missing && !isUploaded;

  SavedPhoto? toSaved() => isReal
      ? SavedPhoto(id: id!, localPath: localPath!, sizeBytes: compressedKb * 1024, remoteUrl: remoteUrl, publicId: publicId)
      : null;
}

/// A real photo as stored with a saved draft (SQLite table `draft_photos`).
class SavedPhoto {
  const SavedPhoto({required this.id, required this.localPath, required this.sizeBytes, this.remoteUrl, this.publicId});

  final String id;
  final String localPath;
  final int sizeBytes;
  final String? remoteUrl;
  final String? publicId;
}

/// The listing currently being written in the sell form.
class ListingDraft {
  ListingDraft({required this.categoryId, required this.photos, required this.savedAt});

  final String categoryId;
  final List<DraftPhoto> photos;
  String title = '';
  String description = '';
  String price = '';

  /// Identical units for sale, as typed.
  String quantity = '1';

  /// Sizes and colors with their units; they replace [quantity]. Empty: one
  /// kind only.
  List<DraftVariant> variants = [];

  /// Where the item is. Null: the wilaya of the seller's profile.
  String? wilayaId;

  /// Section and attributes of the category, by key (`CategoryCatalog`).
  final Map<String, String> fieldValues = {};

  /// Only in drafts saved by an earlier version, see `SellFormConfig`.
  final Map<String, int> chipValues = {};
  ItemCondition condition = ItemCondition.veryGood;
  bool openToOffers = true;
  bool duplicateWarning = false;
  bool duplicateShown = false;
  String savedAt;

  /// Most units of one listing (the limit of the backend).
  static const maxQuantity = 999;
  int get quantityValue => (int.tryParse(quantity) ?? 1).clamp(1, maxQuantity);

  /// Every unit, whatever its size or color.
  int get units => variants.isEmpty ? quantityValue : variants.fold(0, (n, v) => n + v.quantity);

  /// Nothing was written or chosen yet.
  bool get isEmpty =>
      photos.isEmpty && title.trim().isEmpty && description.trim().isEmpty && price.isEmpty && fieldValues.isEmpty && variants.isEmpty;

  int get priceValue => int.tryParse(price) ?? 0;
}

/// A draft saved on the "Me" dashboard. Keeps everything typed in the form
/// so resuming it restores the same listing.
class SavedDraft {
  const SavedDraft({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.photoCount,
    required this.uploadFailed,
    this.description = '',
    this.price = '',
    this.condition = ItemCondition.veryGood,
    this.openToOffers = true,
    this.fieldValues = const {},
    this.chipValues = const {},
    this.photos = const [],
    this.publishKey,
    this.quantity = 1,
    this.variants = const [],
    this.wilayaId,
    this.editedAt,
  });

  /// Snapshot of the form being edited.
  /// [uploadFailed] marks a draft whose publication is waiting for the
  /// network or failed.
  factory SavedDraft.fromDraft(String id, ListingDraft d, {bool uploadFailed = false, String? publishKey}) => SavedDraft(
        id: id,
        title: LocalizedText.all(d.title.trim().isEmpty ? '—' : d.title.trim()),
        categoryId: d.categoryId,
        photoCount: d.photos.length,
        uploadFailed: uploadFailed,
        description: d.description,
        price: d.price,
        condition: d.condition,
        openToOffers: d.openToOffers,
        fieldValues: Map.unmodifiable(d.fieldValues),
        chipValues: Map.unmodifiable(d.chipValues),
        photos: List.unmodifiable([for (final p in d.photos) ?p.toSaved()]),
        publishKey: publishKey,
        quantity: d.quantityValue,
        variants: List.unmodifiable(d.variants),
        wilayaId: d.wilayaId,
        editedAt: AppClock.now(),
      );

  final String id;
  final LocalizedText title;
  final String categoryId;
  final int photoCount;
  final bool uploadFailed;
  final String description;

  /// Digits only, as typed ('' when not set yet).
  final String price;
  final ItemCondition condition;
  final bool openToOffers;
  final Map<String, String> fieldValues;
  final Map<String, int> chipValues;

  /// The real photos, in order (empty for simulated photos and for drafts
  /// saved before photos were stored; [photoCount] still counts those).
  final List<SavedPhoto> photos;

  /// Sent as `Idempotency-Key` when publishing: set at the first publish
  /// attempt and kept until the listing is published, so a retry can never
  /// create the listing twice.
  final String? publishKey;

  /// Identical units for sale. Not used with [variants].
  final int quantity;
  final List<DraftVariant> variants;
  final String? wilayaId;

  /// When it was last changed; null in the demo.
  final DateTime? editedAt;

  /// Photos that are on the phone where the draft was started, not here.
  int get photosElsewhere => photos.isEmpty && editedAt != null ? photoCount : 0;

  int get units => variants.isEmpty ? quantity : variants.fold(0, (n, v) => n + v.quantity);
}
