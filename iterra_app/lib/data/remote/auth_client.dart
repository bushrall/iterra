import 'package:http/http.dart' as http;

/// The HTTP client shared by every backend service: adds the session token
/// and reports when the server no longer accepts it.
class AuthClient extends http.BaseClient {
  AuthClient([http.Client? inner]) : _inner = inner ?? http.Client();

  final http.Client _inner;

  /// Token of the signed-in account, null when signed out.
  String? token;

  /// Called when the server answers 401 to a request sent with the current
  /// token: the session expired or was ended elsewhere.
  void Function()? onSessionEnded;

  /// Called with whether the server could be reached, after every request.
  void Function(bool reachable)? onReachability;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final sent = token;
    if (sent != null) request.headers['authorization'] = 'Bearer $sent';
    final http.StreamedResponse response;
    try {
      response = await _inner.send(request);
    } catch (_) {
      onReachability?.call(false);
      rethrow;
    }
    onReachability?.call(true);
    if (response.statusCode == 401 && sent != null && sent == token) onSessionEnded?.call();
    return response;
  }

  @override
  void close() => _inner.close();
}
