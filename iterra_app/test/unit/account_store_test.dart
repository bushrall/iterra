import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/local/session_local_data_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone whose Keystore does not work.
class _BrokenVault extends FlutterSecureStorage {
  const _BrokenVault();

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) =>
      throw PlatformException(code: 'keystore');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const old = {'token': 'secret-token', 'profile': {'id': 7}};

  Future<String?> preferences() async => (await SharedPreferences.getInstance()).getString('account.v1');

  test('the token is kept apart from the profile, and both are forgotten', () async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    const store = SecureAccountStore();
    expect(await store.read(), isNull);
    await store.save(const StoredAccount(token: 'secret-token', profile: {'id': 7}));
    expect(await preferences(), isNot(contains('secret-token')));
    final saved = await store.read();
    expect((saved!.token, saved.profile['id']), ('secret-token', 7));
    await store.clear();
    expect(await store.read(), isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  test('somebody signed in with an earlier version stays signed in', () async {
    SharedPreferences.setMockInitialValues({'account.v1': jsonEncode(old)});
    FlutterSecureStorage.setMockInitialValues({});
    expect((await const SecureAccountStore().read())!.token, 'secret-token');
    expect(await preferences(), isNot(contains('secret-token')), reason: 'moved to the encrypted storage');
    expect((await const SecureAccountStore().read())!.token, 'secret-token');
  });

  test('a phone without a working Keystore keeps its old session', () async {
    SharedPreferences.setMockInitialValues({'account.v1': jsonEncode(old)});
    expect((await const SecureAccountStore(_BrokenVault()).read())!.token, 'secret-token');
    expect(await preferences(), contains('secret-token'));
  });
}
