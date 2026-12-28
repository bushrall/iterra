import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'app/live_backend.dart';
import 'app/theme/app_design.dart';
import 'core/notifications/fcm_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    FcmService.registerBackgroundHandler();
    firebaseReady = true;
    debugPrint('[FCM] Firebase initialised');
  } catch (e) {
    // The marketplace keeps working without push notifications.
    debugPrint('[FCM] Firebase initialisation failed: $e');
  }
  // Starts in the editorial redesign; the original MVP stays one switch away
  // (Settings → Design) or with --dart-define=ITERRA_DESIGN=legacy.
  runApp(IterraApp(design: AppDesign.launchDefault, live: LiveBackend(), launchAnimation: true));
  // After the first frame request, so startup is not delayed by the
  // token request.
  if (firebaseReady) unawaited(FcmService.start());
}
