import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Why Google could not say who somebody is.
class GoogleProblem implements Exception {
  const GoogleProblem(this.message, {this.noAccount = false});

  final String message;

  /// The phone has no Google account to choose from.
  final bool noAccount;

  @override
  String toString() => 'GoogleProblem: $message';
}

/// Asks Google who somebody is. The answer, an ID token, is only a claim:
/// the backend checks its signature, its audience and its date.
class GoogleAccounts {
  Future<void>? _ready;

  /// The ID token of the account chosen in Google's own sheet, null when the
  /// sheet was closed. [clientId]: the Web client of the backend.
  Future<String?> idToken(String clientId) async {
    try {
      await (_ready ??= GoogleSignIn.instance.initialize(serverClientId: clientId));
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw const GoogleProblem('no ID token');
      return token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      final text = '${e.code.name}: ${e.description}';
      throw GoogleProblem(text, noAccount: '${e.description}'.toLowerCase().contains('no credential'));
    } on PlatformException catch (e) {
      _ready = null;
      throw GoogleProblem('$e');
    } on MissingPluginException catch (e) {
      _ready = null;
      throw GoogleProblem('$e');
    }
  }

  /// Lets another Google account be chosen next time.
  Future<void> forget() async {
    if (_ready == null) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Only a convenience: Iterra's own session has already ended.
    }
  }
}
