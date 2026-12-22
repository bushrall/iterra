import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../core/config/api_config.dart';
import '../photos/photo_issue.dart';
import 'api_exception.dart';

/// One photo stored by the backend on Cloudinary.
class UploadedImage {
  const UploadedImage({required this.secureUrl, required this.publicId});
  final String secureUrl;
  final String publicId;
}

/// `POST /uploads/images` of the Iterra backend. The backend holds the
/// Cloudinary credentials; the app never sees them.
abstract interface class ImageUploadApi {
  /// Uploads the photo at [path]. [photoId] makes a repeated upload of the
  /// same photo return the image already stored. [onProgress] gets the
  /// share of bytes sent (0 to 1).
  ///
  /// Throws an [ApiException] when the backend cannot be used or refuses
  /// the photo, a [PhotoException] (missingFile) when the file is gone.
  Future<UploadedImage> upload(String path, {required String photoId, void Function(double sent)? onProgress});

  void close();
}

class HttpImageUploadApi implements ImageUploadApi {
  HttpImageUploadApi({String? baseUrl, http.Client? client, Duration? timeout})
      : _baseUrl = ApiConfig.normalize(baseUrl ?? ApiConfig.baseUrl),
        _client = client ?? http.Client(),
        _timeout = timeout ?? ApiConfig.uploadTimeout;

  final String _baseUrl;
  final http.Client _client;
  final Duration _timeout;

  Uri get _uri => Uri.parse('$_baseUrl/uploads/images');

  static const _types = {'jpg', 'jpeg', 'png', 'webp'};

  @override
  Future<UploadedImage> upload(String path, {required String photoId, void Function(double sent)? onProgress}) async {
    final file = File(path);
    final List<int> bytes;
    try {
      bytes = await file.readAsBytes();
    } on FileSystemException catch (e) {
      throw PhotoException(PhotoIssue.missingFile, e.message);
    }
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    final multipart = http.MultipartRequest('POST', _uri)
      ..headers['accept'] = 'application/json'
      ..fields['photo_ids'] = photoId
      // The backend checks the type from the content, not from the name.
      ..files.add(http.MultipartFile.fromBytes('files', bytes, filename: '$photoId.${_types.contains(ext) ? ext : 'jpg'}'));

    // Re-send the multipart body through a counting stream for progress.
    final body = multipart.finalize();
    final total = multipart.contentLength;
    final request = http.StreamedRequest('POST', _uri)
      ..headers.addAll(multipart.headers)
      ..contentLength = total;
    var sent = 0;
    body.listen(
      (chunk) {
        request.sink.add(chunk);
        sent += chunk.length;
        if (total > 0) onProgress?.call(sent / total);
      },
      onDone: request.sink.close,
      onError: request.sink.addError,
      cancelOnError: true,
    );

    final http.Response response;
    try {
      response = await _client.send(request).then(http.Response.fromStream).timeout(_timeout);
    } on TimeoutException {
      throw ApiException(ApiErrorKind.timeout, 'No answer from $_baseUrl within ${_timeout.inSeconds} s');
    } on SocketException catch (e) {
      throw ApiException(ApiErrorKind.network, 'Cannot reach $_baseUrl: ${e.message}');
    } on http.ClientException catch (e) {
      throw ApiException(ApiErrorKind.network, 'Cannot reach $_baseUrl: ${e.message}');
    }
    if (response.statusCode != 201) {
      // 4xx: the photo or request was refused (type, size, rate limit).
      // 5xx: Cloudinary failed (502) or uploads are not configured (503).
      throw ApiException.fromResponse(response);
    }
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final item = (json['items'] as List<dynamic>).single as Map<String, dynamic>;
      final url = item['secure_url'] as String;
      final publicId = item['public_id'] as String;
      // Only HTTPS image URLs go into a listing.
      if (!url.startsWith('https://') || publicId.isEmpty) throw const FormatException('not a secure URL');
      return UploadedImage(secureUrl: url, publicId: publicId);
    } on FormatException catch (e) {
      throw ApiException(ApiErrorKind.badResponse, 'Unexpected upload response: ${e.message}');
    } on TypeError catch (e) {
      throw ApiException(ApiErrorKind.badResponse, 'Unexpected upload response: $e');
    } on StateError catch (e) {
      throw ApiException(ApiErrorKind.badResponse, 'Unexpected upload response: ${e.message}');
    }
  }

  @override
  void close() => _client.close();
}
