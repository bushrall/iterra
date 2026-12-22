import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../flutter_test_config.dart' as app;

/// These tests talk to a real server, so they run in real time instead of
/// the fake clock of the other tests.
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  LiveTestWidgetsFlutterBinding.ensureInitialized().framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  return app.testExecutable(testMain);
}
