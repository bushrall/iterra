import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the phone lets Iterra do. This is the system's permission; what
/// somebody wants to hear about is `AppSettingsController.channelOn`.
enum PhonePermission {
  /// Not known (yet), or not a phone that can tell (tests).
  unknown,

  /// Never answered: the system's own dialog can be shown.
  notAsked,
  granted,

  /// Refused, or switched off in the phone's settings. Asking again would
  /// show nothing: only the settings can change it.
  denied,
}

/// The notification permission of the phone, see `MainActivity.kt`.
class PhoneNotifications extends ChangeNotifier {
  static const _channel = MethodChannel('dz.iterra/notifications');

  PhonePermission _permission = PhonePermission.unknown;
  PhonePermission get permission => _permission;
  bool get granted => _permission == PhonePermission.granted;

  /// Reads the permission. It can change at any time in the phone's
  /// settings, so the app checks again whenever it comes back to the front.
  Future<PhonePermission> check() => _call('status');

  /// Shows the system's dialog when nobody has answered it yet; otherwise
  /// only says how things stand.
  Future<PhonePermission> request() => _call('request');

  /// Opens the page of the phone's settings about Iterra's notifications.
  Future<bool> openSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openSettings') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<PhonePermission> _call(String method) async {
    var now = PhonePermission.unknown;
    try {
      now = PhonePermission.values.asNameMap()[await _channel.invokeMethod<String>(method)] ?? PhonePermission.unknown;
    } on PlatformException catch (e) {
      debugPrint('Iterra: notification permission not readable ($e)');
    } on MissingPluginException {
      // Not on Android.
    }
    if (now != _permission) {
      _permission = now;
      notifyListeners();
    }
    return now;
  }
}
