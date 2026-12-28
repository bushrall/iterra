import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What is kept on the phone between launches for the demo sign-in:
/// that someone is signed in, and the name and e-mail shown in the app.
///
/// This is not a credential. There is no password, token or secret here:
/// the app's authentication is a local simulation (no auth server), so the
/// saved state only remembers that the local sign-in flow was completed.
class StoredSession {
  const StoredSession({required this.email, required this.displayName});

  final String email;
  final String displayName;
}

/// Keeps the demo session across app restarts.
abstract interface class SessionLocalDataSource {
  /// The saved session, or null when nobody is signed in.
  Future<StoredSession?> read();

  /// Remembers that [session] is signed in.
  Future<void> save(StoredSession session);

  /// Forgets the saved session (log out).
  Future<void> clear();
}

/// [SessionLocalDataSource] backed by `shared_preferences`
/// (SharedPreferences on Android, NSUserDefaults on iOS).
class SharedPrefsSessionLocalDataSource implements SessionLocalDataSource {
  const SharedPrefsSessionLocalDataSource();

  static const signedInKey = 'session.signedIn';
  static const emailKey = 'session.email';
  static const displayNameKey = 'session.displayName';

  @override
  Future<StoredSession?> read() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(signedInKey) != true) return null;
    return StoredSession(email: prefs.getString(emailKey) ?? '', displayName: prefs.getString(displayNameKey) ?? '');
  }

  @override
  Future<void> save(StoredSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(emailKey, session.email);
    await prefs.setString(displayNameKey, session.displayName);
    // Written last: a half-written session reads as signed out.
    await prefs.setBool(signedInKey, true);
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    // Removed first, for the same reason.
    await prefs.remove(signedInKey);
    await prefs.remove(emailKey);
    await prefs.remove(displayNameKey);
  }
}

/// The signed-in account as kept on the phone: the session token and the
/// last known profile. Never the password.
class StoredAccount {
  const StoredAccount({required this.token, required this.profile});

  final String token;

  /// The answer of `GET /me`.
  final Map<String, dynamic> profile;
}

/// Keeps the account session of the live app across restarts.
abstract interface class AccountStore {
  Future<StoredAccount?> read();
  Future<void> save(StoredAccount account);
  Future<void> clear();
}

/// The token is encrypted with a key that never leaves the phone (Android
/// Keystore); the profile, which is no secret, stays in the preferences.
/// Android backups leave both out (see `android:allowBackup` in the
/// manifest). The server keeps only a hash of the token, ends it when the
/// person signs out or changes the password, and lets it expire after a
/// period without use.
class SecureAccountStore implements AccountStore {
  const SecureAccountStore([this._vault = const FlutterSecureStorage()]);

  final FlutterSecureStorage _vault;

  static const _profileKey = 'account.v1';
  static const _tokenKey = 'account.token';

  @override
  Future<StoredAccount?> read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_profileKey);
    if (raw == null) return null;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final profile = json['profile'] as Map<String, dynamic>;
    // Versions before the encrypted storage kept the token with the profile:
    // it is moved, so that nobody has to sign in again.
    if (json['token'] case final String old) {
      final account = StoredAccount(token: old, profile: profile);
      try {
        await save(account);
      } catch (_) {
        // Left where it is, and tried again at the next launch.
      }
      return account;
    }
    final token = await _vault.read(key: _tokenKey);
    return token == null ? null : StoredAccount(token: token, profile: profile);
  }

  @override
  Future<void> save(StoredAccount account) async {
    await _vault.write(key: _tokenKey, value: account.token);
    await (await SharedPreferences.getInstance()).setString(_profileKey, jsonEncode({'profile': account.profile}));
  }

  @override
  Future<void> clear() async {
    // Without the profile the app starts signed out, whatever happens next.
    await (await SharedPreferences.getInstance()).remove(_profileKey);
    await _vault.delete(key: _tokenKey);
  }
}
