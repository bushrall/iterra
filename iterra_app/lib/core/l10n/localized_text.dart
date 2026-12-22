import 'app_language.dart';

/// A piece of user-facing text in the three app languages.
/// Used by mock data (listing titles, descriptions, categories…).
class LocalizedText {
  const LocalizedText(this.en, this.fr, this.ar);

  /// Same text in every language (brand names, sizes, model numbers).
  const LocalizedText.all(String text)
      : en = text,
        fr = text,
        ar = text;

  /// Appends a suffix (an amount, a number) to every language version.
  LocalizedText withSuffix(String suffix) => LocalizedText('$en$suffix', '$fr$suffix', '$ar$suffix');

  final String en;
  final String fr;
  final String ar;

  String of(AppLanguage lang) => switch (lang) {
        AppLanguage.en => en,
        AppLanguage.fr => fr,
        AppLanguage.ar => ar,
      };

  /// True when any language version contains [query] (case-insensitive).
  bool matches(String query) {
    final q = query.toLowerCase();
    return en.toLowerCase().contains(q) || fr.toLowerCase().contains(q) || ar.contains(query);
  }
}
