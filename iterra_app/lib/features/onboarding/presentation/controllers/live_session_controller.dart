import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../data/local/session_local_data_source.dart';
import '../../../../data/remote/account_dto.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../data/remote/auth_client.dart';
import '../../../../data/remote/google_accounts.dart';
import '../../../../data/remote/iterra_api.dart';
import 'session_controller.dart';

/// How a Google sign-in ended. [needsPassword]: the address belongs to an
/// account with a password, which has to be typed once to link the two.
/// [failed]: see [SessionController.lastError].
enum GoogleResult { signedIn, created, needsPassword, cancelled, failed }

/// Accounts on the backend. The session token is saved on the phone with the
/// last known profile, so a launch without a connection still opens the app
/// signed in; the server is asked again as soon as it answers.
class LiveSessionController extends SessionController {
  LiveSessionController(this._api, this._client, this._ids, {AccountStore? accounts, GoogleAccounts? google})
      : _accounts = accounts ?? const SecureAccountStore(),
        _google = google ?? GoogleAccounts() {
    _client.onSessionEnded = _sessionEnded;
  }

  final IterraApi _api;
  final AuthClient _client;
  final AccountIds _ids;
  final AccountStore _accounts;
  final GoogleAccounts _google;

  AuthOptionsDto _options = const AuthOptionsDto();
  Future<void>? _loadingOptions;
  bool _optionsKnown = false;
  String? _googleToken;

  /// What a suspended person just signed in with: it proves who appeals.
  /// Only in memory, until the next try.
  ({String email, String password, String? google})? _refused;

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
  /// A new account confirms its address, when the server can send e-mails.
  @override
  bool get needsVerification => _me != null && !_me!.emailVerified && _options.emailCodes;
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

  /// Which ways to sign in the server offers. Until it has answered: an
  /// e-mail and a password.
  AuthOptionsDto get options => _options;

  /// Asks the server once; tried again at the next call after a failure.
  Future<void> loadOptions() => _loadingOptions ??= _loadOptions();

  Future<void> _loadOptions() async {
    if (_optionsKnown) return;
    try {
      _options = await _api.authOptions();
      _optionsKnown = true;
      _notify();
    } on ApiException catch (e) {
      debugPrint('Iterra: ways to sign in not known ($e)');
    } finally {
      _loadingOptions = null;
    }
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
        await loadOptions();
      });

  @override
  Future<LoginResult> signIn(String email, String password) async {
    final ok = await _run(() async => _start(await _api.login(email.trim(), password)));
    _refused = _lastError?.code == 'account_suspended' ? (email: email.trim(), password: password, google: null) : null;
    if (ok) return LoginResult.success;
    return switch (_lastError?.code) {
      'invalid_credentials' => LoginResult.wrongCredentials,
      'too_many_attempts' => LoginResult.lockedOut,
      _ => LoginResult.failed,
    };
  }

  /// Contests the suspension that refused the last sign-in.
  Future<bool> appealSuspension(String message) => _run(() async {
        final (:email, :password, :google) = _refused!;
        await _api.appealSuspension(email: email, password: password, googleIdToken: google, message: message);
        _refused = null;
      });

  /// Changes my profile or preferences; [changes] uses the names of the API.
  Future<bool> update(Map<String, Object?> changes) => _run(() async => _store(await _api.updateMe(changes)));

  /// Sends a new code to my address.
  Future<bool> sendEmailCode() => _run(_api.sendEmailCode);

  Future<bool> verifyEmail(String code) => _run(() async => _store(await _api.verifyEmail(code)));

  /// Replaces an address typed wrong, before it is confirmed. The server
  /// sends a code to the new one.
  Future<bool> correctEmail(String email, String password) => _run(() async => _store(await _api.correctEmail(email.trim(), password)));

  /// True once the server has accepted the request, whether or not an
  /// account uses [email]: it never says.
  Future<bool> forgotPassword(String email) => _run(() => _api.forgotPassword(email.trim()));

  /// Sets a new password with the code received, and signs in. The other
  /// sessions of the account end.
  Future<bool> resetPassword({required String email, required String code, required String next}) =>
      _run(() async => _start(await _api.resetPassword(email: email.trim(), code: code, next: next)));

  /// Signs in with Google, or creates the account the first time.
  Future<GoogleResult> signInWithGoogle(String language) async {
    final token = await _askGoogle();
    if (token == null) return _lastError == null ? GoogleResult.cancelled : GoogleResult.failed;
    return _signInWithGoogle(token, language: language);
  }

  /// The password asked by [GoogleResult.needsPassword].
  Future<GoogleResult> linkWithPassword(String password, String language) async {
    final token = _googleToken;
    if (token == null) return GoogleResult.cancelled;
    return _signInWithGoogle(token, password: password, language: language);
  }

  Future<GoogleResult> _signInWithGoogle(String token, {String? password, required String language}) async {
    var created = false;
    final ok = await _run(() async {
      final result = await _api.google(token, password: password, wilayaId: super.wilayaId, language: language);
      created = result.created;
      _start(result);
    });
    _googleToken = null;
    _refused = _lastError?.code == 'account_suspended' ? (email: '', password: '', google: token) : null;
    if (ok) return created ? GoogleResult.created : GoogleResult.signedIn;
    // Kept for the password step, and for another try after a wrong one.
    if (const {'link_required', 'invalid_credentials', 'wrong_password'}.contains(_lastError?.code)) _googleToken = token;
    return _lastError?.code == 'link_required' ? GoogleResult.needsPassword : GoogleResult.failed;
  }

  /// False with no [lastError] when Google's sheet was closed.
  Future<bool> linkGoogle() async {
    final token = await _askGoogle();
    return token != null && await _run(() async => _store(await _api.linkGoogle(token)));
  }

  Future<bool> unlinkGoogle() => _run(() async => _store(await _api.unlinkGoogle()));

  Future<String?> _askGoogle() async {
    _lastError = null;
    await loadOptions();
    final client = _options.googleClientId;
    try {
      if (client == null) throw const GoogleProblem('not offered by the server');
      return await _google.idToken(client);
    } on GoogleProblem catch (e) {
      debugPrint('Iterra: $e');
      _lastError = ApiException(ApiErrorKind.badResponse, e.message, code: e.noAccount ? 'google_no_account' : 'google_token_invalid');
      return null;
    }
  }

  /// An account without a password proves itself with Google instead of
  /// [current]. False with no [lastError] when Google's sheet was closed.
  Future<bool> changePassword(String current, String next) async {
    final (ok, google) = await _prove();
    if (!ok) return false;
    final changed = await _run(() => _api.changePassword(current: current, next: next, googleIdToken: google));
    if (changed && google != null) await refresh();
    return changed;
  }

  /// Closes the account for good. The server checks the password again, or
  /// Google's answer for an account without one.
  Future<bool> deleteAccount(String password) async {
    final (ok, google) = await _prove();
    return ok &&
        await _run(() async {
          await _api.deleteAccount(password, googleIdToken: google);
          _end();
        });
  }

  Future<(bool, String?)> _prove() async {
    if (_me?.hasPassword ?? true) return (true, null);
    final token = await _askGoogle();
    return (token != null, token);
  }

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

  @override
  bool get interestsChosen => !(me?.json.containsKey('interests') ?? false) || me!.json['interests'] != null;

  /// Kept on the account too, so that every phone picks the same way.
  @override
  void confirmPreferences() {
    // Absent: a backend from before the recommendations.
    if (!signedIn || !(me?.json.containsKey('interests') ?? false)) return;
    unawaited(update({
      'interests': {'categories': [...categories]..sort(), 'min_price': budget.start.round(), 'max_price': budget.end.round()},
    }));
  }

  /// Chosen on another phone.
  void restoreInterests() {
    if (me?.json['interests'] case {'categories': final List<dynamic> chosen, 'min_price': final int? from, 'max_price': final int? to} when chosen.isNotEmpty) {
      restorePreferences({...preferencesJson(), 'categories': chosen, 'budget': [from ?? budget.start, to ?? budget.end]});
    }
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
    unawaited(_google.forget());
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
  bool verifyCode(String code) => throw UnsupportedError('Use verifyEmail');
  @override
  void signInWithProvider() => throw UnsupportedError('Use signInWithGoogle');

  @override
  void dispose() {
    _disposed = true;
    _client.onSessionEnded = null;
    super.dispose();
  }
}
