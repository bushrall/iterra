import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../features/settings/presentation/controllers/app_settings_controller.dart';
import 'app_language.dart';
import 'localized_text.dart';

export 'strings/common_strings.dart';
export 'strings/onboarding_strings.dart';
export 'strings/home_strings.dart';
export 'strings/search_strings.dart';
export 'strings/product_strings.dart';
export 'strings/sell_strings.dart';
export 'strings/messages_strings.dart';
export 'strings/handover_strings.dart';
export 'strings/saved_strings.dart';
export 'strings/profile_strings.dart';
export 'strings/settings_strings.dart';
export 'strings/editorial_strings.dart';
export 'strings/account_strings.dart';
export 'strings/deal_strings.dart';
export 'strings/error_strings.dart';
export 'strings/identity_strings.dart';
export 'strings/trust_strings.dart';
export 'strings/stock_strings.dart';
export 'strings/variant_strings.dart';
export 'strings/discovery_strings.dart';
export 'strings/desk_strings.dart';

/// Entry point for every user-facing string.
///
/// Strings are grouped by feature in `lib/core/l10n/strings/*.dart` as
/// extension getters on this class, e.g. `context.strings.homeFeatured`.
/// Each getter calls [t] with the English, French and Arabic versions.
class AppStrings {
  const AppStrings(this.lang);

  final AppLanguage lang;

  String t(String en, String fr, String ar) => switch (lang) {
        AppLanguage.en => en,
        AppLanguage.fr => fr,
        AppLanguage.ar => ar,
      };

  String of(LocalizedText text) => text.of(lang);

  bool get isRtl => lang.isRtl;
}

extension StringsContext on BuildContext {
  /// The strings for the current app language (rebuilds when it changes).
  AppStrings get strings => AppStrings(select<AppSettingsController, AppLanguage>((s) => s.language));

  /// Same as [strings] without subscribing to changes (for callbacks).
  AppStrings get stringsNow => AppStrings(read<AppSettingsController>().language);

  /// Resolve a [LocalizedText] in the current language.
  String loc(LocalizedText text) => text.of(select<AppSettingsController, AppLanguage>((s) => s.language));
}
