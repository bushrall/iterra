import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_language.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/pressable.dart';
import '../../../settings/presentation/controllers/app_settings_controller.dart';
import '../widgets/onboarding_page.dart';

/// Onboarding step 1: pick the app language; each option is set in its own script.
class LanguagePickScreen extends StatelessWidget {
  const LanguagePickScreen({super.key});

  static const _samples = {
    AppLanguage.ar: ('Arabic · RTL', 'أشياء تستحق حياة ثانية'),
    AppLanguage.fr: ('French', 'Les objets méritent une seconde vie.'),
    AppLanguage.en: ('English', 'Things deserve a second life.'),
  };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final current = context.select<AppSettingsController, AppLanguage>((c) => c.language);
    return OnboardingPage(
      step: 1,
      children: [
        Text(s.stepOf(1, OnboardingPage.stepCount), style: t.meta),
        const SizedBox(height: AppSpacing.sm),
        AccentText(s.languageHeadline, style: t.display2),
        const SizedBox(height: AppSpacing.sm),
        Text(s.languageBody, style: t.body),
        const SizedBox(height: AppSpacing.xl),
        for (final lang in [AppLanguage.ar, AppLanguage.fr, AppLanguage.en]) ...[
          _LanguageCard(language: lang, selected: lang == current, englishName: _samples[lang]!.$1, sample: _samples[lang]!.$2),
          const SizedBox(height: AppSpacing.md),
        ],
        const SizedBox(height: AppSpacing.md),
        AppButton.primary(label: s.continueLabel, expand: true, onPressed: () => context.push(Routes.preferences)),
      ],
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({required this.language, required this.selected, required this.englishName, required this.sample});
  final AppLanguage language;
  final bool selected;
  final String englishName;
  final String sample;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final ar = language == AppLanguage.ar;
    final family = ar ? AppFonts.arabic : AppFonts.sans;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: '${language.nativeName}, $englishName',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => context.read<AppSettingsController>().setLanguage(language),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: AppRadius.cardAll,
            border: Border.all(color: selected ? c.textPrimary : c.surface2, width: 1.5),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Text(language.nativeName, textDirection: language.direction, style: TextStyle(fontFamily: family, fontSize: 30, height: 1.2, color: c.textPrimary)),
              const Spacer(),
              AppRadio(selected: selected),
            ]),
            const SizedBox(height: AppSpacing.sm),
            Text(sample, textDirection: language.direction, textAlign: ar ? TextAlign.right : TextAlign.left, style: t.small.copyWith(fontFamily: family)),
            const SizedBox(height: AppSpacing.sm),
            Text(englishName, style: t.meta),
          ]),
        ),
      ),
    );
  }
}
