import 'package:material_ui/material_ui.dart';

import '../../../../data/local/session_local_data_source.dart';
import '../../../../data/remote/api_exception.dart';

/// Result of a login attempt. The demo account tells a wrong password from
/// an unknown e-mail; the backend never does ([wrongCredentials]), so nobody
/// can find out who has an account. [failed]: see [SessionController.lastError].
enum LoginResult { success, wrongPassword, unknownEmail, lockedOut, wrongCredentials, failed }

/// Local, mock authentication and the onboarding preferences that feed the
/// For You feed. No credentials leave the device; there is no backend.
///
/// The signed-in state survives app restarts: every successful sign-in
/// (e-mail login, registration once the code is verified, Google
/// simulation) is saved on the phone through [SessionLocalDataSource], and
/// [logout] clears it. Call [restore] once at launch, before choosing the
/// first screen. Only the signed-in flag, the name and the e-mail are
/// saved, never the password; this is a demo session, not a secure login.
///
/// The app itself runs `LiveSessionController`, which signs in on the
/// backend. The screens use [signIn], [createAccount] and [logout], which
/// both versions have.
class SessionController extends ChangeNotifier {
  SessionController({SessionLocalDataSource? store}) : _store = store ?? const SharedPrefsSessionLocalDataSource();

  /// Demo account (see README).
  static const demoEmail = 'meriem.a@mail.dz';
  static const demoPassword = 'secondlife';

  /// Demo e-mail verification code (shown as a hint on the code screen).
  static const demoVerificationCode = '482917';
  static const maxLoginAttempts = 3;

  final SessionLocalDataSource _store;

  bool _signedIn = false;
  bool _restored = false;
  bool _disposed = false;
  Future<void>? _restoring;
  Future<void> _writes = Future.value();
  String _email = demoEmail;
  String _displayName = 'Meriem A.';
  int _attemptsLeft = maxLoginAttempts;

  // Preferences collected during onboarding.
  final Set<String> _categories = {'clothing', 'phones'};
  String _size = 'M';
  RangeValues _budget = const RangeValues(1000, 20000);
  String _wilayaId = 'alger';

  bool get signedIn => _signedIn;

  /// Whether a new account must type a code before it is signed in.
  bool get needsVerification => true;

  /// What the backend answered to the last call that failed.
  ApiException? get lastError => null;

  /// Whether [restore] has finished (the saved session, if any, is loaded).
  bool get restored => _restored;
  String get email => _email;
  String get displayName => _displayName;
  int get attemptsLeft => _attemptsLeft;
  Set<String> get categories => Set.unmodifiable(_categories);
  String get size => _size;
  RangeValues get budget => _budget;
  String get wilayaId => _wilayaId;

  /// Loads the session saved by a previous launch. Runs once; later calls
  /// return the same future. Never throws: if the saved state cannot be
  /// read, the user is simply signed out.
  Future<void> restore() => _restoring ??= _restore();

  Future<void> _restore() async {
    try {
      final saved = await _store.read();
      if (saved != null) {
        _signedIn = true;
        if (saved.email.isNotEmpty) _email = saved.email;
        if (saved.displayName.isNotEmpty) _displayName = saved.displayName;
      }
    } catch (e) {
      debugPrint('Iterra: saved session not readable, starting signed out ($e)');
    }
    _restored = true;
    if (!_disposed) notifyListeners();
  }

  /// Completes once every save and clear started so far is written.
  Future<void> get pendingWrites => _writes;

  void _saveSession() => _write(() => _store.save(StoredSession(email: _email, displayName: _displayName)));

  void _clearSession() => _write(_store.clear);

  /// Writes run one after the other, in call order, so a quick
  /// sign-in then log-out always ends signed out on disk.
  void _write(Future<void> Function() write) {
    _writes = _writes.then((_) async {
      try {
        await write();
      } catch (e) {
        debugPrint('Iterra: session not saved ($e)');
      }
    });
  }

  /// Starts a registration (the account is created once the code is verified).
  void register({required String name, required String email}) {
    _displayName = name.trim();
    _email = email.trim();
    notifyListeners();
  }

  /// Creates an account. True when it worked; otherwise [lastError] says why.
  Future<bool> createAccount({required String name, required String email, required String password, required String language}) async {
    register(name: name, email: email);
    return true;
  }

  /// Signs in with an e-mail and a password.
  Future<LoginResult> signIn(String email, String password) async => login(email, password);

  bool verifyCode(String code) {
    if (code != demoVerificationCode) return false;
    _signedIn = true;
    _saveSession();
    notifyListeners();
    return true;
  }

  LoginResult login(String email, String password) {
    if (_attemptsLeft <= 0) return LoginResult.lockedOut;
    if (email.trim().toLowerCase() != _email.toLowerCase()) return LoginResult.unknownEmail;
    if (password != demoPassword) {
      _attemptsLeft--;
      notifyListeners();
      return _attemptsLeft <= 0 ? LoginResult.lockedOut : LoginResult.wrongPassword;
    }
    _attemptsLeft = maxLoginAttempts;
    _signedIn = true;
    _saveSession();
    notifyListeners();
    return LoginResult.success;
  }

  /// Google sign-in is simulated: it succeeds immediately.
  void signInWithProvider() {
    _signedIn = true;
    _saveSession();
    notifyListeners();
  }

  void logout() {
    _signedIn = false;
    _attemptsLeft = maxLoginAttempts;
    _clearSession();
    notifyListeners();
  }

  /// The choices behind "Picked for you", as saved on the phone.
  Map<String, Object?> preferencesJson() => {
        'categories': [..._categories],
        'size': _size,
        'budget': [_budget.start, _budget.end],
      };

  /// False while the choices are only the ones the app starts with.
  bool get interestsChosen => true;

  /// The person confirmed them. The live session tells the account.
  void confirmPreferences() {}

  void restorePreferences(Map<String, dynamic> json) {
    if (json case {'categories': final List<dynamic> categories, 'size': final String size, 'budget': [final num from, final num to]}) {
      _categories
        ..clear()
        ..addAll(categories.whereType<String>());
      _size = size;
      _budget = RangeValues(from.toDouble(), to.toDouble());
      notifyListeners();
    }
  }

  void toggleCategory(String id) {
    _categories.contains(id) ? _categories.remove(id) : _categories.add(id);
    notifyListeners();
  }

  void setSize(String size) {
    _size = size;
    notifyListeners();
  }

  void setBudget(RangeValues v) {
    _budget = v;
    notifyListeners();
  }

  void setWilaya(String id) {
    _wilayaId = id;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
