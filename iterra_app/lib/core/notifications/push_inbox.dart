import 'package:flutter/foundation.dart';

/// Hands push notifications over from Firebase to the app, without either
/// side depending on the other: the app also runs without Firebase (tests,
/// a phone without Google Play services).
///
/// Listeners are told when the token changes, a notification arrives while
/// the app is open, or one was tapped.
class PushInbox extends ChangeNotifier {
  static final instance = PushInbox();

  String? _token;
  Map<String, String>? _opened;
  int _received = 0;

  /// Address of this phone for push notifications, null until known.
  String? get token => _token;

  /// How many arrived while the app was open.
  int get received => _received;

  /// Whether a notification that arrives now should be displayed. The app
  /// answers no for the conversation that is on the screen.
  bool Function(Map<String, String> data)? shouldShow;

  set token(String? value) {
    if (value == null || value == _token) return;
    _token = value;
    notifyListeners();
  }

  void arrived() {
    _received++;
    notifyListeners();
  }

  void open(Map<String, String> data) {
    _opened = data;
    notifyListeners();
  }

  /// The tapped notification, once.
  Map<String, String>? takeOpened() {
    final v = _opened;
    _opened = null;
    return v;
  }

  /// The page a notification is about, or null.
  static String? routeOf(Map<String, String> data) {
    final conversation = int.tryParse(data['conversation_id'] ?? '');
    final listing = int.tryParse(data['listing_id'] ?? '');
    return switch (data['kind']) {
      'review_received' => '/seller/me',
      'price_drop' when listing != null => '/product/srv$listing',
      'reservation_requested' when conversation == null => '/reservation-requests',
      'report_updated' || 'account_warning' || 'account_restricted' || 'account_reinstated' || 'listing_taken_down' || 'listing_restored' || 'account_suspended' || 'account_disabled' || 'appeal_accepted' || 'appeal_rejected' || 'appeal_received' => '/notifications',
      _ when conversation != null => '/chat/c$conversation',
      _ when data.containsKey('kind') => '/notifications',
      _ => null,
    };
  }
}
