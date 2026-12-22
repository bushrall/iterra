import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../firebase_options.dart';
import 'push_inbox.dart';

/// Background / terminated-state handler for FCM data and notification
/// messages. Must stay a top-level function marked as an entry point: it
/// runs in its own isolate, so Firebase is initialised again here.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('[FCM] background message: ${_describe(message)}');
}

/// Title and body to show for a message received while the app is open,
/// or null when there is nothing to show.
///
/// A notification payload is used as is. A data-only message is shown
/// only if it carries a `title` or `body` key; other data messages are
/// silent and only logged.
({String? title, String? body})? foregroundContent(RemoteMessage message) {
  final n = message.notification;
  if (n != null) {
    if ((n.title ?? '').isEmpty && (n.body ?? '').isEmpty) return null;
    return (title: n.title, body: n.body);
  }
  final title = message.data['title']?.toString();
  final body = message.data['body']?.toString();
  if ((title ?? '').isEmpty && (body ?? '').isEmpty) return null;
  return (title: title, body: body);
}

/// Firebase Cloud Messaging: permission, token, foreground messages and
/// notification taps. What it learns goes to the [PushInbox], where the app
/// picks it up; this class does not touch the UI, navigation or any other
/// app state.
///
/// Android does not display FCM notifications while the app is in the
/// foreground, so those are shown with flutter_local_notifications. In the
/// background or when terminated, Android displays them itself and nothing
/// is shown here, so a message never appears twice.
class FcmService {
  FcmService._();

  static bool _started = false;

  static final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();

  /// High-importance channel used for notifications shown in the foreground.
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'iterra_high_importance',
    'Iterra notifications',
    description: 'Messages received while Iterra is open.',
    importance: Importance.high,
  );

  /// Completes with true once local notifications are ready; false if
  /// their initialisation failed (foreground messages are then only logged).
  static Future<bool>? _localReady;

  static Future<bool> _initLocalNotifications() async {
    try {
      await _local.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (response) => _openPayload(response.payload),
      );
      await _local
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel);
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _openPayload(launch!.notificationResponse?.payload);
      }
      debugPrint('[FCM] local notifications ready');
      return true;
    } catch (e) {
      debugPrint('[FCM] local notifications unavailable: $e');
      return false;
    }
  }

  /// A tap on a notification shown by the app itself: its data travels as JSON.
  static void _openPayload(String? payload) {
    if (payload == null) return;
    try {
      _open(jsonDecode(payload) as Map<String, dynamic>);
    } on FormatException {
      // Not one of ours.
    }
  }

  static void _open(Map<String, dynamic> data) => PushInbox.instance.open(_strings(data));

  static Map<String, String> _strings(Map<String, dynamic> data) => {for (final e in data.entries) e.key: '${e.value}'};

  static Future<void> _showForeground(RemoteMessage message) async {
    final content = foregroundContent(message);
    if (content == null) return;
    if (!await (_localReady ?? Future.value(false))) return;
    try {
      await _local.show(
        id: (message.messageId ?? DateTime.now().toIso8601String()).hashCode & 0x7fffffff,
        title: content.title,
        body: content.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: jsonEncode(message.data),
      );
    } catch (e) {
      debugPrint('[FCM] could not show foreground notification: $e');
    }
  }

  /// Registers the background handler. Call after Firebase.initializeApp
  /// and before runApp.
  static void registerBackgroundHandler() {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  /// Reads the token and listens for messages. Never throws: a missing token
  /// (e.g. no Google Play services / offline) is only logged. The permission
  /// is asked later, through [PushInbox.askPermission], once somebody is
  /// signed in and knows what the notifications are for.
  static Future<void> start() async {
    if (_started) return;
    _started = true;
    final messaging = FirebaseMessaging.instance;
    _localReady = _initLocalNotifications();

    FirebaseMessaging.onMessage.listen((message) {
      debugPrint('[FCM] foreground message: ${_describe(message)}');
      final inbox = PushInbox.instance..arrived();
      if (inbox.shouldShow?.call(_strings(message.data)) ?? true) unawaited(_showForeground(message));
    });
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('[FCM] notification tapped (app in background): ${_describe(message)}');
      _open(message.data);
    });

    try {
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        debugPrint('[FCM] app opened from notification (terminated): ${_describe(initial)}');
        _open(initial.data);
      }
    } catch (e) {
      debugPrint('[FCM] getInitialMessage failed: $e');
    }

    PushInbox.instance.askPermission = () async {
      try {
        // Android 13+ shows the system dialog; older versions grant it at
        // install. Asking again after an answer shows nothing.
        final settings = await messaging.requestPermission();
        debugPrint('[FCM] permission: ${settings.authorizationStatus.name}');
      } catch (e) {
        debugPrint('[FCM] permission request failed: $e');
      }
    };
    // Goes with getToken() below, see there.
    // ignore: deprecated_member_use
    messaging.onTokenRefresh.listen((token) => PushInbox.instance.token = token);

    try {
      // getToken() is deprecated in firebase_messaging 17 in favour of
      // register()/onRegistered (Firebase Installation ID), but the
      // registration token it returns is what Firebase Console's
      // "Send test message" expects, so it is kept for Sprint 1.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      PushInbox.instance.token = token;
      // The token is printed in debug builds only, so it can be pasted into
      // Firebase Console > Messaging > "Send test message".
      if (token == null) {
        debugPrint('[FCM] token unavailable');
      } else if (kDebugMode) {
        debugPrint('[FCM] token: $token');
      } else {
        debugPrint('[FCM] token received');
      }
    } catch (e) {
      debugPrint('[FCM] token unavailable: $e');
    }
  }
}

String _describe(RemoteMessage m) {
  final n = m.notification;
  return 'id=${m.messageId} title=${n?.title} body=${n?.body} data=${m.data}';
}
