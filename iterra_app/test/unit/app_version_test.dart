import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/features/settings/presentation/screens/settings_screen.dart';

void main() {
  test('Settings shows the same version and build as pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*(\S+)\+(\d+)\s*$', multiLine: true)
        .firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml has no version: line');
    final expected = '${match!.group(1)} · build ${match.group(2)}';
    expect(SettingsScreen.appVersion, expected);
  });
}
