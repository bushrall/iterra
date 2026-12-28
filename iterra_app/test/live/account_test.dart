// Accounts in the running app, against the real backend code: refused
// sign-ins, protected pages, restarts, profile and password.
// How to run it: see two_people_test.dart.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';

import 'live_phones.dart';

void main() {
  late TestServer server;
  setUpAll(() async {
    if (backendPython.isEmpty) return;
    HttpOverrides.global = null;
    server = await TestServer.start();
  });
  tearDownAll(() async {
    if (backendPython.isNotEmpty) await server.stop();
  });

  testWidgets('wrong e-mail or password, and an e-mail already used', skip: backendPython.isEmpty, (tester) async {
    final owner = await Neighbour.join(server, 'Lina');
    final phone = LivePhone('Lina', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();

    await desk.tap(phone, s.haveAccount);
    await desk.write(phone, phone.field(s.email), phone.email);
    await desk.write(phone, phone.field(s.password), 'not-the-password');
    await desk.tap(phone, s.logInWithEmail);
    await desk.sees(phone, s.wrongCredentials);
    expect(phone.location, '/login');
    await desk.picture(phone, 'wrong_password');

    // The same words for an unknown address: nobody learns who has an account.
    await desk.write(phone, phone.field(s.email), 'nobody@example.test');
    await desk.tap(phone, s.logInWithEmail);
    await desk.sees(phone, s.wrongCredentials);

    await desk.tap(phone, s.createAnAccount);
    await desk.write(phone, phone.field(s.displayName), 'Lina');
    await desk.write(phone, phone.field(s.email), phone.email);
    await desk.write(phone, phone.field(s.password), 'another-password-1');
    await desk.tap(phone, s.createAccount);
    await desk.finds(phone, s.emailTaken);
    expect(phone.read<SessionController>().signedIn, isFalse);

    // The right password opens the account.
    await desk.tap(phone, s.logIn);
    await desk.write(phone, phone.field(s.email), phone.email);
    await desk.write(phone, phone.field(s.password), password);
    await desk.tap(phone, s.logInWithEmail);
    await desk.isAt(phone, '/home');
    owner.leave();
    await desk.close();
  });

  testWidgets('pages behind the sign-in, a restart and a log out', skip: backendPython.isEmpty, (tester) async {
    final phone = LivePhone('Samir', server);
    final desk = Desk(tester, [phone]);
    await desk.show();
    await desk.isAt(phone, '/welcome');
    for (final page in ['/home', '/me', '/settings/profile', '/chat/c1']) {
      phone.go(page);
      await desk.wait(200);
      expect(phone.location, '/welcome', reason: page);
    }

    await desk.join(phone);
    expect(phone.account.saved!.profile.toString(), isNot(contains(password)));
    await desk.restart(phone);
    await desk.isAt(phone, '/home');
    expect(phone.read<SessionController>().displayName, 'Samir');

    // Without a connection the app still opens on the account.
    phone.connection.cut = true;
    await desk.restart(phone);
    await desk.isAt(phone, '/home');

    phone.read<SessionController>().logout();
    await desk.isAt(phone, '/welcome');
    expect(phone.account.saved, isNull);
    await desk.restart(phone);
    await desk.isAt(phone, '/welcome');
    await desk.close();
  });

  testWidgets('profile editing, and a password change ends the other phone', skip: backendPython.isEmpty, (tester) async {
    final phone = LivePhone('Nadia', server);
    final other = LivePhone('Nadia', server);
    final desk = Desk(tester, [phone, other]);
    final s = phone.s;
    await desk.show();
    await desk.join(phone);
    await other.read<SessionController>().signIn(phone.email, password);
    await desk.open(other, '/home');

    await desk.push(phone, '/settings/profile');
    await desk.write(phone, phone.field(s.displayName), 'Nadia B.');
    await desk.write(phone, phone.field(s.aboutYou), 'Books and lamps.');
    await desk.picture(phone, 'edit_profile');
    await desk.tap(phone, s.saveChanges);
    await desk.until(phone, () => phone.read<SessionController>().displayName == 'Nadia B.', 'the new name');
    await desk.open(phone, '/me');
    await desk.finds(phone, 'Books and lamps.');

    await desk.push(phone, '/settings/password');
    await desk.write(phone, phone.field(s.currentPassword), 'wrong-password');
    await desk.write(phone, phone.field(s.newPassword), 'a-new-password-2');
    await desk.tapOn(phone, phone.button(s.changePassword), 'the button');
    await desk.finds(phone, s.wrongPassword);
    await desk.write(phone, phone.field(s.currentPassword), password);
    await desk.tapOn(phone, phone.button(s.changePassword), 'the button');
    await desk.until(phone, () => phone.location != '/settings/password', 'the end of the change');

    // The other phone is signed out at its next request, and says why.
    await desk.isAt(other, '/welcome');
    await desk.picture(other, 'session_ended');
    expect(phone.read<SessionController>().signedIn, isTrue);
    await desk.close();
  });
}
