import 'package:material_ui/material_ui.dart';

/// The three languages of the app. Arabic switches the layout to RTL.
enum AppLanguage {
  en('English', 'EN', TextDirection.ltr),
  fr('Français', 'FR', TextDirection.ltr),
  ar('العربية', 'ع', TextDirection.rtl);

  const AppLanguage(this.nativeName, this.shortCode, this.direction);

  final String nativeName;
  final String shortCode;
  final TextDirection direction;

  Locale get locale => Locale(name);
  bool get isRtl => direction == TextDirection.rtl;
}
