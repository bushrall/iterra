import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/models/search_filters.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/field_label.dart';
import '../../../../shared/widgets/inputs/price_range_slider.dart';
import '../../../../shared/widgets/inputs/select_field.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../controllers/session_controller.dart';
import '../widgets/onboarding_page.dart';

/// Onboarding step 3: categories, size, budget and wilaya feed "For you".
class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  static const _sizes = ['XS', 'S', 'M', 'L', 'XL'];
  bool _showCategoryError = false;

  void _continue() {
    final session = context.read<SessionController>();
    if (session.categories.isEmpty) {
      setState(() => _showCategoryError = true);
      return;
    }
    session.confirmPreferences();
    context.push(Routes.notificationPermission);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final session = context.watch<SessionController>();
    final ref = context.read<ReferenceRepository>();
    final wilaya = ref.wilaya(session.wilayaId);
    return OnboardingPage(
      step: 2,
      action: AppButton.text(label: s.skip, onPressed: () => context.go(Routes.home)),
      children: [
        AccentText(s.prefsHeadline, style: t.display2),
        const SizedBox(height: AppSpacing.sm),
        Text(s.prefsBody, style: t.body),
        const SizedBox(height: AppSpacing.xxl),
        FieldLabel(s.categoriesLabel),
        const SizedBox(height: AppSpacing.sm),
        ChipWrap(children: [
          for (final cat in ref.categories.where((x) => x.id != 'other'))
            AppChip(
              label: context.loc(cat.label),
              icon: cat.icon,
              selected: session.categories.contains(cat.id),
              onTap: () {
                session.toggleCategory(cat.id);
                setState(() => _showCategoryError = false);
              },
            ),
        ]),
        if (_showCategoryError) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(liveRegion: true, child: Text(s.pickOneCategory, style: t.caption.copyWith(color: c.error))),
        ],
        const SizedBox(height: AppSpacing.xxl),
        FieldLabel(s.clothingSize),
        const SizedBox(height: AppSpacing.sm),
        ChipWrap(children: [
          for (final size in _sizes) AppChip(label: size, selected: session.size == size, onTap: () => session.setSize(size)),
        ]),
        const SizedBox(height: AppSpacing.xxl),
        FieldLabel(
          s.budget,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            PriceText(session.budget.start.round()),
            Text(' – ', style: t.caption),
            PriceText(session.budget.end.round()),
          ]),
        ),
        const SizedBox(height: AppSpacing.sm),
        PriceRangeSlider(
          values: session.budget,
          min: 0,
          max: SearchFilters.maxPriceLimit.toDouble(),
          divisions: SearchFilters.maxPriceLimit ~/ SearchFilters.priceStep,
          onChanged: session.setBudget,
        ),
        const SizedBox(height: AppSpacing.lg),
        FieldLabel(s.yourWilaya),
        const SizedBox(height: AppSpacing.sm),
        SelectField(
          icon: AppIcons.pin,
          value: '${wilaya.code} · ${context.loc(wilaya.name)}',
          semanticLabel: s.yourWilaya,
          onTap: () async {
            final id = await showWilayaSheet(context, selectedId: session.wilayaId);
            if (id != null) session.setWilaya(id);
          },
        ),
        const SizedBox(height: AppSpacing.huge),
        AppButton.primary(label: s.buildMyFeed, expand: true, onPressed: _continue),
      ],
    );
  }
}
