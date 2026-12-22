import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/notifications/fcm_service.dart';

void main() {
  group('foreground FCM content', () {
    test('a notification payload shows its title and body', () {
      const m = RemoteMessage(notification: RemoteNotification(title: 'Hi', body: 'New offer'));
      expect(foregroundContent(m), (title: 'Hi', body: 'New offer'));
    });

    test('a data message with title/body keys is shown', () {
      const m = RemoteMessage(data: {'title': 'Price drop', 'body': 'Now 2000 DA'});
      expect(foregroundContent(m), (title: 'Price drop', body: 'Now 2000 DA'));
    });

    test('a data message without title/body stays silent', () {
      const m = RemoteMessage(data: {'listingId': '42'});
      expect(foregroundContent(m), isNull);
    });

    test('an empty notification stays silent', () {
      const m = RemoteMessage(notification: RemoteNotification());
      expect(foregroundContent(m), isNull);
    });
  });
}
