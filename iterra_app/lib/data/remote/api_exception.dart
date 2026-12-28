import 'dart:convert';

import 'package:http/http.dart' as http;

/// Why a backend call failed. The UI picks a localised message from it.
enum ApiErrorKind {
  /// The server could not be reached (no network, wrong address, server down).
  network,

  /// The server did not answer in time.
  timeout,

  /// The server refused the data (HTTP 4xx, mostly 422 validation errors).
  invalidRequest,

  /// The server or its database failed (HTTP 5xx).
  server,

  /// The answer was not the JSON the app expects.
  badResponse,
}

/// A failed call to the Iterra backend.
class ApiException implements Exception {
  const ApiException(this.kind, this.message, {this.statusCode, this.code, this.extra = const {}});

  /// The error described by an answer with an unexpected status code.
  factory ApiException.fromResponse(http.Response response) {
    final status = response.statusCode;
    final kind = status >= 500 ? ApiErrorKind.server : (status >= 400 ? ApiErrorKind.invalidRequest : ApiErrorKind.badResponse);
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    var detail = text.length > 300 ? '${text.substring(0, 300)}…' : text;
    String? code;
    var extra = const <String, Object?>{};
    try {
      final json = jsonDecode(text);
      if (json is Map<String, dynamic>) {
        if (json['detail'] != null) detail = jsonEncode(json['detail']);
        if (json['code'] is String) code = json['code'] as String;
        extra = {...json}
          ..remove('detail')
          ..remove('code');
      }
    } on FormatException {
      // Not JSON (a proxy page): the raw text above is kept.
    }
    return ApiException(kind, 'HTTP $status: $detail', statusCode: status, code: code, extra: extra);
  }

  final ApiErrorKind kind;

  /// Technical detail for logs and tests (not shown to users as is).
  final String message;
  final int? statusCode;

  /// The backend's stable name for a refused action ("offer_expired",
  /// "wrong_code"...). The UI translates it, see `ErrorStrings`.
  final String? code;

  /// Further fields of the error body, such as `attempts_left`.
  final Map<String, Object?> extra;

  /// The server read the request and said no: sending it again as it is
  /// changes nothing. (401 is about the session, 404 may be an older server.)
  bool get isRefusal => kind == ApiErrorKind.invalidRequest && statusCode != 401 && statusCode != 404 && statusCode != 429;

  @override
  String toString() => 'ApiException(${kind.name}${statusCode == null ? '' : ', $statusCode'}${code == null ? '' : ', $code'}): $message';
}
