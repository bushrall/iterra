import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_design.dart';
import '../../../../core/l10n/app_language.dart';

enum ContactPolicy { anyone, verifiedOnly }

/// Profile details whose audience the user can choose in Privacy.
enum PrivacyField { location, lastActive, soldArchive }

/// Kinds of push notification the user can switch on or off.
enum NotificationChannel { offers, requests, reservations, handovers, savedSearches, priceDrops, messages, account, editorial }

/// App-wide preferences: language, theme, network simulation, notification
/// permission and switches, privacy. Everything is kept in memory.
class AppSettingsController extends ChangeNotifier {
  AppSettingsController({this._language = AppLanguage.en, this._themeMode = ThemeMode.light, this._design = AppDesign.legacy});

  /// The preferences as saved on the phone.
  Map<String, Object?> toJson() => {
        'language': _language.name,
        'theme': _themeMode.name,
        'notificationsAllowed': _notificationsAllowed,
        'dataSaver': _dataSaver,
      };

  /// Restores saved preferences; unknown or missing values keep the default.
  void restore(Map<String, dynamic> json) {
    _language = AppLanguage.values.asNameMap()[json['language']] ?? _language;
    _themeMode = ThemeMode.values.asNameMap()[json['theme']] ?? _themeMode;
    _notificationsAllowed = json['notificationsAllowed'] as bool? ?? _notificationsAllowed;
    _dataSaver = json['dataSaver'] as bool? ?? _dataSaver;
    notifyListeners();
  }

  /// Takes over what the account says about messages and notifications.
  void applyAccount({required ContactPolicy contactPolicy, required Set<NotificationChannel> muted, required bool quietHours}) {
    _contactPolicy = contactPolicy;
    _quietHours = quietHours;
    for (final c in accountChannels) {
      _channels[c] = !muted.contains(c);
    }
    notifyListeners();
  }

  /// The channels the backend sends notifications for, in the order of the
  /// settings page. They are kept with the account.
  static const accountChannels = {
    NotificationChannel.messages,
    NotificationChannel.offers,
    NotificationChannel.requests,
    NotificationChannel.reservations,
    NotificationChannel.handovers,
    NotificationChannel.priceDrops,
    NotificationChannel.account,
  };

  AppLanguage _language;
  ThemeMode _themeMode;
  AppDesign _design;
  bool _online = true;
  bool _notificationsAllowed = true;
  bool _dataSaver = true;
  bool _hideExactSpot = true;
  bool _quietHours = true;
  ContactPolicy _contactPolicy = ContactPolicy.verifiedOnly;
  final Map<PrivacyField, int> _visibility = {PrivacyField.location: 0, PrivacyField.lastActive: 0, PrivacyField.soldArchive: 0};
  final Map<NotificationChannel, bool> _channels = {
    for (final c in NotificationChannel.values) c: c != NotificationChannel.editorial,
  };

  AppLanguage get language => _language;
  ThemeMode get themeMode => _themeMode;

  /// Which visual version is shown (original MVP or editorial redesign).
  AppDesign get design => _design;
  bool get isOnline => _online;

  /// The simulated permission of the demo. The live app asks the phone, see
  /// `PhoneNotifications`.
  bool get notificationsAllowed => _notificationsAllowed;
  bool get dataSaver => _dataSaver;
  bool get hideExactSpot => _hideExactSpot;
  ContactPolicy get contactPolicy => _contactPolicy;
  bool get quietHours => _quietHours;
  bool channelOn(NotificationChannel c) => _channels[c] ?? false;

  /// Index of the chosen audience option for [f] (0 is the default).
  int visibility(PrivacyField f) => _visibility[f] ?? 0;

  bool isDark(BuildContext context) =>
      _themeMode == ThemeMode.dark ||
      (_themeMode == ThemeMode.system && MediaQuery.platformBrightnessOf(context) == Brightness.dark);

  void setLanguage(AppLanguage value) {
    if (value == _language) return;
    _language = value;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void setDesign(AppDesign value) {
    if (value == _design) return;
    _design = value;
    notifyListeners();
  }

  void toggleDesign() => setDesign(_design.isEditorial ? AppDesign.legacy : AppDesign.editorial);

  void toggleTheme(BuildContext context) => setThemeMode(isDark(context) ? ThemeMode.light : ThemeMode.dark);

  void setOnline(bool value) {
    if (value == _online) return;
    _online = value;
    notifyListeners();
  }

  void setNotificationsAllowed(bool value) {
    _notificationsAllowed = value;
    notifyListeners();
  }

  void toggleChannel(NotificationChannel c) {
    _channels[c] = !channelOn(c);
    notifyListeners();
  }

  void setDataSaver(bool v) {
    _dataSaver = v;
    notifyListeners();
  }

  void setHideExactSpot(bool v) {
    _hideExactSpot = v;
    notifyListeners();
  }

  void setQuietHours(bool v) {
    _quietHours = v;
    notifyListeners();
  }

  void setVisibility(PrivacyField f, int option) {
    _visibility[f] = option;
    notifyListeners();
  }

  void setContactPolicy(ContactPolicy p) {
    _contactPolicy = p;
    notifyListeners();
  }
}
