import 'dart:convert';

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
///
/// The token sits in the app's private preferences, which Android backups
/// leave out (see `android:allowBackup` in the manifest). The server keeps
/// only a hash of it, ends it when the person signs out or changes the
/// password, and lets it expire after a period without use.
abstract interface class AccountStore {
  Future<StoredAccount?> read();
  Future<void> save(StoredAccount account);
  Future<void> clear();
}

class SharedPrefsAccountStore implements AccountStore {
  const SharedPrefsAccountStore();

  static const _key = 'account.v1';

  @override
  Future<StoredAccount?> read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return null;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return StoredAccount(token: json['token'] as String, profile: json['profile'] as Map<String, dynamic>);
  }

  @override
  Future<void> save(StoredAccount account) async =>
      (await SharedPreferences.getInstance()).setString(_key, jsonEncode({'token': account.token, 'profile': account.profile}));

  @override
  Future<void> clear() async => (await SharedPreferences.getInstance()).remove(_key);
}
