import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../controllers/app_settings_controller.dart';

/// Language setting: switches the whole layout, including direction.
class LanguageSettingsScreen extends StatelessWidget {
  const LanguageSettingsScreen({super.key});

  /// The slogan, written in each language itself.
  static const _samples = {
    AppLanguage.en: 'Things deserve a second life.',
    AppLanguage.fr: 'Les objets méritent une seconde vie.',
    AppLanguage.ar: 'أشياء تستحق حياة ثانية',
  };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final settings = context.watch<AppSettingsController>();
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.languageRow),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.list(children: [
            for (final lang in AppLanguage.values)
              Semantics(
                selected: settings.language == lang,
                inMutuallyExclusiveGroup: true,
                child: ListRow(
                  leading: AppRadio(selected: settings.language == lang),
                  title: lang.nativeName,
                  titleStyle: lang.isRtl ? t.listTitle.copyWith(fontFamily: AppFonts.arabic) : null,
                  subtitle: _samples[lang],
                  subtitleDirection: lang.direction,
                  trailing: Text(lang.isRtl ? 'RTL' : 'LTR', style: t.meta),
                  onTap: () => settings.setLanguage(lang),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            Text(s.languageFooter, style: t.small),
          ]),
        ),
      ],
    );
  }
}
