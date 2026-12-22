import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/local/session_local_data_source.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Simulates closing and reopening the app: the in-memory copy of the
/// preferences is dropped, so the next read comes from the stored values,
/// and a brand-new controller is created.
Future<SessionController> relaunch() async {
  SharedPreferences.resetStatic();
  final s = SessionController();
  await s.restore();
  return s;
}

Future<Map<String, Object>> storedValues() async {
  SharedPreferences.resetStatic();
  final prefs = await SharedPreferences.getInstance();
  return {for (final k in prefs.getKeys()) k: prefs.get(k)!};
}

class _BrokenStore implements SessionLocalDataSource {
  @override
  Future<StoredSession?> read() async => throw StateError('disk unreadable');
  @override
  Future<void> save(StoredSession session) async => throw StateError('disk full');
  @override
  Future<void> clear() async => throw StateError('disk full');
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
  });

  group('Persistent demo session', () {
    test('first launch: nothing saved, signed out once restored', () async {
      final s = SessionController();
      expect(s.restored, isFalse);
      await s.restore();
      expect(s.restored, isTrue);
      expect(s.signedIn, isFalse);
      expect(await storedValues(), isEmpty);
    });

    test('a successful e-mail login is saved, without the password', () async {
      final s = SessionController();
      await s.restore();
      expect(s.login(SessionController.demoEmail, SessionController.demoPassword), LoginResult.success);
      await s.pendingWrites;
      final values = await storedValues();
      expect(values[SharedPrefsSessionLocalDataSource.signedInKey], isTrue);
      expect(values[SharedPrefsSessionLocalDataSource.emailKey], SessionController.demoEmail);
      expect(values.values.any((v) => '$v'.contains(SessionController.demoPassword)), isFalse);
      expect(values.keys.any((k) => k.toLowerCase().contains('password') || k.toLowerCase().contains('token')), isFalse);
    });

    test('a failed login saves nothing', () async {
      final s = SessionController();
      await s.restore();
      expect(s.login(SessionController.demoEmail, 'wrong-one'), LoginResult.wrongPassword);
      expect(s.login('who@else.dz', SessionController.demoPassword), LoginResult.unknownEmail);
      await s.pendingWrites;
      expect(await storedValues(), isEmpty);
      expect((await relaunch()).signedIn, isFalse);
    });

    test('registration is saved once the code is verified, with the new name and e-mail', () async {
      final s = SessionController();
      await s.restore();
      s.register(name: 'Lina B.', email: 'lina@mail.dz');
      await s.pendingWrites;
      expect(await storedValues(), isEmpty, reason: 'not signed in before the code');
      expect(s.verifyCode('000000'), isFalse);
      expect(s.verifyCode(SessionController.demoVerificationCode), isTrue);
      await s.pendingWrites;

      final again = await relaunch();
      expect(again.signedIn, isTrue);
      expect(again.displayName, 'Lina B.');
      expect(again.email, 'lina@mail.dz');
    });

    test('the simulated Google sign-in is saved', () async {
      final s = SessionController();
      await s.restore();
      s.signInWithProvider();
      await s.pendingWrites;
      expect((await relaunch()).signedIn, isTrue);
    });

    test('a signed-in user is restored by a new controller after a restart', () async {
      final s = SessionController();
      await s.restore();
      s.login(SessionController.demoEmail, SessionController.demoPassword);
      await s.pendingWrites;
      s.dispose();

      final again = await relaunch();
      expect(again.signedIn, isTrue);
      expect(again.displayName, 'Meriem A.');
      expect(again.email, SessionController.demoEmail);
      // And it stays signed in over further restarts.
      expect((await relaunch()).signedIn, isTrue);
    });

    test('logout clears the saved session; the next launch is signed out', () async {
      final s = SessionController();
      await s.restore();
      s.login(SessionController.demoEmail, SessionController.demoPassword);
      await s.pendingWrites;
      final again = await relaunch();
      expect(again.signedIn, isTrue);

      var notified = false;
      again.addListener(() => notified = true);
      again.logout();
      expect(again.signedIn, isFalse);
      expect(notified, isTrue, reason: 'the UI updates at once');
      await again.pendingWrites;
      expect(await storedValues(), isEmpty);
      expect((await relaunch()).signedIn, isFalse);
    });

    test('a quick sign-in then log-out ends signed out on disk (writes keep their order)', () async {
      final s = SessionController();
      await s.restore();
      s.signInWithProvider();
      s.logout();
      s.login(SessionController.demoEmail, SessionController.demoPassword);
      s.logout();
      await s.pendingWrites;
      expect((await relaunch()).signedIn, isFalse);
    });

    test('restore runs once and notifies listeners when done', () async {
      final s = SessionController();
      var calls = 0;
      s.addListener(() => calls++);
      final first = s.restore();
      expect(identical(first, s.restore()), isTrue);
      await first;
      expect(calls, 1);
    });

    test('unreadable or unwritable storage never crashes: the user is signed out', () async {
      final s = SessionController(store: _BrokenStore());
      await s.restore();
      expect(s.restored, isTrue);
      expect(s.signedIn, isFalse);
      expect(s.login(SessionController.demoEmail, SessionController.demoPassword), LoginResult.success);
      s.logout();
      await s.pendingWrites;
      expect(s.signedIn, isFalse);
    });
  });
}
