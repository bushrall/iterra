// Confirming an address, forgotten passwords and Google, through the pages
// and the real backend code. The e-mails are read from the test server, and
// Google's sheet is answered by the test.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/data/remote/api_exception.dart';
import 'package:iterra/features/onboarding/presentation/controllers/live_session_controller.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:iterra/shared/widgets/inputs/code_input.dart';
import 'package:material_ui/material_ui.dart';

import 'live_phones.dart';

void main() {
  late TestServer server;

  setUpAll(() async {
    if (backendPython.isEmpty) return;
    HttpOverrides.global = null;
    server = await TestServer.start(email: true);
  });
  tearDownAll(() async {
    if (backendPython.isNotEmpty) await server.stop();
  });

  Matcher refused(String code) => throwsA(isA<ApiException>().having((e) => e.code, 'code', code));
  LiveSessionController sessionOf(LivePhone p) => p.read<SessionController>() as LiveSessionController;

  Future<void> type(Desk desk, LivePhone p, String code) async {
    for (final digit in code.split('')) {
      await desk.tapOn(p, find.descendant(of: p.within(find.byType(NumericKeypad)), matching: find.text(digit)), 'the key $digit');
    }
  }

  String wrong(String code) => code == '111111' ? '222222' : '111111';

  Future<void> register(Desk desk, LivePhone p) async {
    final s = p.s;
    await desk.tap(p, s.continueWithEmail);
    await desk.write(p, p.field(s.displayName), p.owner);
    await desk.write(p, p.field(s.email), p.email);
    await desk.write(p, p.field(s.password), password);
    await desk.tap(p, s.createAccount);
    await desk.isAt(p, '/verify');
  }

  testWidgets('a new account confirms its address before it can publish', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)),
      (tester) async {
    final phone = LivePhone('Hiba', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await register(desk, phone);
    await desk.picture(phone, 'verify');
    await expectLater(phone.sells('Too early'), refused('email_not_verified'));

    // A wrong code says how many attempts are left.
    final code = await server.codeSentTo(phone.email);
    await type(desk, phone, wrong(code));
    await desk.sees(phone, s.attemptsLeftCode(4));
    await desk.picture(phone, 'verify_wrong');

    // Later: the app opens, and the refused action brings the page back.
    await desk.tap(phone, s.verifyLater);
    await desk.isAt(phone, '/onboarding/language');
    await desk.open(phone, '/me');
    await desk.sees(phone, s.mustVerifyBody);
    await desk.picture(phone, 'me_unverified');
    await expectLater(phone.sells('Still too early'), refused('email_not_verified'));
    await desk.isAt(phone, '/verify');

    // A code was just sent: the page asks for it instead of sending another.
    await desk.tap(phone, s.sendCode);
    final again = await server.codeSentTo(phone.email);
    await type(desk, phone, again);
    await desk.isAt(phone, '/me');
    expect(sessionOf(phone).me!.emailVerified, isTrue);
    expect(phone.containing(s.mustVerifyBody), findsNothing);
    expect(await phone.sells('Now it works'), isPositive);
    await desk.close();
  });

  testWidgets('an address typed wrong is corrected, five wrong codes lock the code', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)),
      (tester) async {
    final phone = LivePhone('Mistyped', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await register(desk, phone);
    await desk.tap(phone, s.correctAddress);
    await desk.write(phone, phone.field(s.email), 'right@example.test');
    await desk.write(phone, phone.field(s.password), password);
    await desk.tap(phone, s.correctAddress);
    await desk.sees(phone, 'right@example.test');
    final code = await server.codeSentTo('right@example.test');
    for (var i = 0; i < 5; i++) {
      await type(desk, phone, wrong(code));
      await desk.until(phone, () => !sessionOf(phone).busy, 'the answer');
    }
    await type(desk, phone, code);
    await desk.sees(phone, s.codeLockedMail);
    await desk.picture(phone, 'verify_locked');

    // Another one can be asked for after a minute.
    await expectLater(phone.backend.api.sendEmailCode(), refused('code_recently_sent'));
    await server.skip(minutes: 2);
    await phone.backend.api.sendEmailCode();
    final next = await server.codeSentTo('right@example.test');
    await type(desk, phone, next);
    await desk.isAt(phone, '/onboarding/language');
    await desk.close();
  });

  testWidgets('a forgotten password', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    final owner = await Neighbour.join(server, 'Forgetful');
    final phone = LivePhone('Forgetful', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.tap(phone, s.haveAccount);
    await desk.write(phone, phone.field(s.email), phone.email);
    await desk.tap(phone, s.forgot);
    await desk.isAt(phone, '/forgot-password');
    await desk.picture(phone, 'forgot');
    await desk.tap(phone, s.sendCode);
    await desk.sees(phone, s.setNewPassword);
    await desk.wait(800);
    final code = await server.codeSentTo(phone.email);
    await desk.write(phone, phone.field(s.sixDigitCode), wrong(code));
    await desk.write(phone, phone.field(s.newPassword), 'a-new-password-2');
    await desk.tap(phone, s.setNewPassword);
    await desk.sees(phone, s.resetCodeWrong);
    await desk.picture(phone, 'reset_wrong');
    await desk.write(phone, phone.field(s.sixDigitCode), code);
    await desk.tap(phone, s.setNewPassword);
    await desk.isAt(phone, '/home');
    expect(sessionOf(phone).me!.emailVerified, isTrue, reason: 'the code proved the address');

    // The other session ended, the old password no longer works, the code neither.
    await expectLater(owner.api.me(), throwsA(isA<ApiException>()));
    await expectLater(owner.api.login(phone.email, password), refused('invalid_credentials'));
    await expectLater(owner.api.resetPassword(email: phone.email, code: code, next: 'third-password-3'), refused('reset_code_invalid'));
    // An unknown address gets the same answer.
    await owner.api.forgotPassword('nobody-here@example.test');
    owner.leave();
    await desk.close();
  });

  testWidgets('Google: closed, new account, password set, link and unlink', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)), (tester) async {
    final phone = LivePhone('Gmail', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    await desk.sees(phone, s.continueGoogle);
    await desk.picture(phone, 'welcome_google');

    // The sheet is closed: nothing happens, and nothing is said.
    await desk.tap(phone, s.continueGoogle);
    expect(phone.google.asked, 1);
    expect(phone.location, '/welcome');

    // First time: an account without a password, already confirmed.
    phone.google.choose(sub: 'g-1', email: 'gmail@example.test', name: 'Gmail Person');
    await desk.tap(phone, s.continueGoogle);
    await desk.isAt(phone, '/onboarding/language');
    expect(sessionOf(phone).me!.emailVerified, isTrue);
    expect(sessionOf(phone).me!.hasPassword, isFalse);

    // Signing out and in again finds the same account.
    final number = sessionOf(phone).me!.profile.id;
    sessionOf(phone).logout();
    await desk.isAt(phone, '/welcome');
    await desk.tap(phone, s.continueGoogle);
    await desk.isAt(phone, '/home');
    expect(sessionOf(phone).me!.profile.id, number);

    // Unlinking needs another way in: a password is set first.
    await desk.push(phone, '/settings');
    await desk.tap(phone, s.googleRow);
    await desk.tap(phone, s.unlink);
    expect(sessionOf(phone).me!.googleLinked, isTrue);
    await desk.tap(phone, s.setPassword);
    await desk.write(phone, phone.field(s.newPassword), 'my-first-password-1');
    await desk.picture(phone, 'set_password');
    await desk.tapOn(phone, phone.text(s.setPassword).last, 'the button');
    await desk.until(phone, () => sessionOf(phone).me!.hasPassword, 'the password');
    await desk.wait(500);
    await desk.tap(phone, s.googleRow);
    await desk.tap(phone, s.unlink);
    await desk.until(phone, () => !sessionOf(phone).me!.googleLinked, 'Google unlinked');
    await desk.tap(phone, s.googleRow);
    await desk.until(phone, () => sessionOf(phone).me!.googleLinked, 'Google linked');
    await desk.close();
  });

  testWidgets('Google with the address of an account asks for its password once', skip: backendPython.isEmpty, timeout: const Timeout(Duration(minutes: 3)),
      (tester) async {
    final owner = await Neighbour.join(server, 'Classic');
    final number = (await owner.api.me()).profile.id;
    final phone = LivePhone('Classic', server);
    final desk = Desk(tester, [phone]);
    final s = phone.s;
    await desk.show();
    phone.google.choose(sub: 'g-2', email: phone.email);
    await desk.tap(phone, s.continueGoogle);
    await desk.isAt(phone, '/link-google');
    await desk.picture(phone, 'link_google');
    await desk.write(phone, phone.field(s.password), 'not-the-password');
    await desk.tap(phone, s.linkAccount);
    await desk.sees(phone, s.wrongPassword);
    expect(sessionOf(phone).signedIn, isFalse);
    await desk.write(phone, phone.field(s.password), password);
    await desk.tap(phone, s.linkAccount);
    await desk.isAt(phone, '/home');
    expect(sessionOf(phone).me!.profile.id, number, reason: 'the same account, not a second one');

    // Closed with Google's answer or the password; here the password.
    await desk.push(phone, '/settings');
    await desk.tap(phone, s.deleteAccount);
    await desk.write(phone, phone.within(find.byType(EditableText)), password);
    await desk.tapOn(phone, phone.text(s.deleteAccount).last, 'the button');
    await desk.isAt(phone, '/welcome');
    await expectLater(owner.api.login(phone.email, password), throwsA(isA<ApiException>()));
    owner.leave();
    await desk.close();
  });
}
