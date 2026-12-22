import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../data/local/session_local_data_source.dart';
import '../../../../data/remote/account_dto.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../data/remote/auth_client.dart';
import '../../../../data/remote/iterra_api.dart';
import 'session_controller.dart';

/// Accounts on the backend. The session token is saved on the phone with the
/// last known profile, so a launch without a connection still opens the app
/// signed in; the server is asked again as soon as it answers.
class LiveSessionController extends SessionController {
  LiveSessionController(this._api, this._client, this._ids, {AccountStore? accounts})
      : _accounts = accounts ?? const SharedPrefsAccountStore() {
    _client.onSessionEnded = _sessionEnded;
  }

  final IterraApi _api;
  final AuthClient _client;
  final AccountIds _ids;
  final AccountStore _accounts;

  MeDto? _me;
  ApiException? _lastError;
  bool _restored = false;
  bool _expired = false;
  bool _busy = false;
  bool _disposed = false;
  Future<void>? _restoring;
  Future<void> _writes = Future.value();
  Future<void> _last = Future.value();

  /// My account, null when signed out.
  MeDto? get me => _me;

  /// A sign-in, a registration or a profile change is running.
  bool get busy => _busy;

  /// True once after the server ended the session, until a screen says so.
  bool takeSessionExpired() {
    final v = _expired;
    _expired = false;
    return v;
  }

  @override
  bool get signedIn => _me != null;
  @override
  bool get restored => _restored;
  @override
  bool get needsVerification => false;
  @override
  ApiException? get lastError => _lastError;
  @override
  String get email => _me?.email ?? '';
  @override
  String get displayName => _me?.profile.displayName ?? '';
  @override
  String get wilayaId => _me?.profile.wilayaId ?? super.wilayaId;
  @override
  Future<void> get pendingWrites => _writes;

  @override
  Future<void> restore() => _restoring ??= _restore();

  Future<void> _restore() async {
    try {
      final saved = await _accounts.read();
      if (saved != null) {
        final me = MeDto.fromJson(saved.profile);
        _client.token = saved.token;
        _use(me);
      }
    } catch (e) {
      debugPrint('Iterra: saved account not readable, starting signed out ($e)');
    }
    _restored = true;
    _notify();
  }

  /// Reads the account again: ratings and counts change on the server.
  Future<void> refresh() async {
    if (!signedIn) return;
    final number = _ids.myNumber;
    try {
      final me = await _api.me();
      if (_ids.myNumber == number) _store(me);
    } on ApiException catch (e) {
      debugPrint('Iterra: account not refreshed ($e)');
    }
  }

  @override
  Future<bool> createAccount({required String name, required String email, required String password, required String language}) => _run(() async {
        final result = await _api.register(
            email: email.trim(), password: password, displayName: name.trim(), wilayaId: super.wilayaId, language: language);
        _start(result);
      });

  @override
  Future<LoginResult> signIn(String email, String password) async {
    final ok = await _run(() async => _start(await _api.login(email.trim(), password)));
    if (ok) return LoginResult.success;
    return switch (_lastError?.code) {
      'invalid_credentials' => LoginResult.wrongCredentials,
      'too_many_attempts' => LoginResult.lockedOut,
      _ => LoginResult.failed,
    };
  }

  /// Changes my profile or preferences; [changes] uses the names of the API.
  Future<bool> update(Map<String, Object?> changes) => _run(() async => _store(await _api.updateMe(changes)));

  Future<bool> changePassword(String current, String next) => _run(() => _api.changePassword(current: current, next: next));

  /// Closes the account for good. The server checks the password again.
  Future<bool> deleteAccount(String password) => _run(() async {
        await _api.deleteAccount(password);
        _end();
      });

  @override
  void logout() {
    // The phone forgets the session at once; the server is told when it can
    // be reached. The request carries the token being given up.
    final call = _api.logout();
    _end();
    unawaited(call.catchError((Object e) => debugPrint('Iterra: the server was not told about the log out ($e)')));
  }

  @override
  void setWilaya(String id) {
    if (!signedIn) return super.setWilaya(id);
    if (id != wilayaId) unawaited(update({'wilaya_id': id}));
  }

  /// Runs [action] after the ones before it: a change made while another one
  /// is on its way must not be lost.
  Future<bool> _run(Future<void> Function() action) async {
    final before = _last;
    final done = Completer<void>();
    _last = done.future;
    await before;
    _busy = true;
    _lastError = null;
    _notify();
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      _lastError = e;
      return false;
    } finally {
      _busy = false;
      done.complete();
      _notify();
    }
  }

  void _start(AuthResultDto result) {
    _expired = false;
    _client.token = result.token;
    _store(result.user);
  }

  void _use(MeDto me) {
    _me = me;
    _ids.myNumber = me.profile.id;
  }

  void _store(MeDto me) {
    _use(me);
    final token = _client.token;
    if (token != null) _write(() => _accounts.save(StoredAccount(token: token, profile: me.json)));
    _notify();
  }

  void _sessionEnded() {
    if (!signedIn) return;
    _expired = true;
    _end();
  }

  void _end() {
    _client.token = null;
    _me = null;
    _ids.myNumber = null;
    _write(_accounts.clear);
    _notify();
  }

  void _write(Future<void> Function() write) {
    _writes = _writes.then((_) async {
      try {
        await write();
      } catch (e) {
        debugPrint('Iterra: account not saved ($e)');
      }
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // The demo's local account does not exist here.
  @override
  LoginResult login(String email, String password) => throw UnsupportedError('Use signIn');
  @override
  void register({required String name, required String email}) => throw UnsupportedError('Use createAccount');
  @override
  bool verifyCode(String code) => throw UnsupportedError('Accounts need no code');
  @override
  void signInWithProvider() => throw UnsupportedError('Google sign-in is not set up');

  @override
  void dispose() {
    _disposed = true;
    _client.onSessionEnded = null;
    super.dispose();
  }
}
