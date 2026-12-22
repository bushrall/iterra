import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loads the app's real fonts before every test so that layout (and the
/// screenshots) use the same metrics as the running app instead of the
/// square test glyphs.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const families = {
    'Arimo': ['Arimo-Regular', 'Arimo-Medium', 'Arimo-Bold', 'Arimo-Italic'],
    'InterTight': ['InterTight-Light', 'InterTight-Regular', 'InterTight-Medium', 'InterTight-SemiBold', 'InterTight-Bold', 'InterTight-Italic'],
    'InstrumentSerif': ['InstrumentSerif-Regular', 'InstrumentSerif-Italic'],
    'Doto': ['Doto-SemiBold', 'Doto-Bold', 'Doto-ExtraBold', 'Doto-Black'],
    'IBMPlexSansArabic': ['IBMPlexSansArabic-Regular', 'IBMPlexSansArabic-Medium', 'IBMPlexSansArabic-SemiBold', 'IBMPlexSansArabic-Bold'],
    'NotoNaskhArabic': ['NotoNaskhArabic-SemiBold'],
    // Text without an explicit family (system dialogs) falls back to Roboto.
    'Roboto': ['Arimo-Regular', 'Arimo-Medium', 'Arimo-Bold'],
  };
  for (final MapEntry(key: family, value: files) in families.entries) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(rootBundle.load('assets/fonts/$f.ttf'));
    }
    await loader.load();
  }
  // The demo session is saved with shared_preferences: tests use its
  // in-memory store instead of the phone's (no platform channel here).
  SharedPreferences.setMockInitialValues({});
  return testMain();
}
