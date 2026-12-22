import '../remote/image_upload_api.dart';
import 'photo_file_store.dart';
import 'photo_picker.dart';

/// Everything the sell flow needs for real product photos: the gallery,
/// the copies kept on the phone, and the upload to the backend.
///
/// The app passes [PhotoServices.device]; tests pass fakes. Without photo
/// services (older tests, screenshots) the sell flow keeps its simulated
/// photos.
class PhotoServices {
  const PhotoServices({required this.picker, required this.files, required this.uploader});

  factory PhotoServices.device({ImageUploadApi? uploader}) =>
      PhotoServices(picker: DevicePhotoPicker(), files: DevicePhotoFileStore(), uploader: uploader ?? HttpImageUploadApi());

  final PhotoPicker picker;
  final PhotoFileStore files;
  final ImageUploadApi uploader;
}
