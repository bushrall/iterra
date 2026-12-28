import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_language.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/search_filters.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../features/onboarding/presentation/widgets/onboarding_page.dart' show OnboardingPage;
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../../../shared/widgets/inputs/price_range_slider.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';
import '../../../core/notifications/phone_notifications.dart';
import '../../../app/app_mode.dart';

/// "01 / 03" step counter with three hairline segments.
class _Steps extends StatelessWidget {
  const _Steps({required this.current});
  final int current;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    const total = OnboardingPage.stepCount;
    return Semantics(
      label: context.strings.stepOf(current, total),
      excludeSemantics: true,
      child: Row(children: [
        Text('${edIndex(current)} / ${edIndex(total)}', style: ed.t.index.copyWith(color: ed.c.ink)),
        const SizedBox(width: 14),
        for (var i = 1; i <= total; i++) ...[
          if (i > 1) const SizedBox(width: 4),
          Expanded(child: Container(height: 2, color: i <= current ? ed.c.ink : ed.c.line)),
        ],
      ]),
    );
  }
}

/// Step 1: the app language, each option set in its own script.
class EdLanguagePickScreen extends StatelessWidget {
  const EdLanguagePickScreen({super.key});

  static const _samples = {
    AppLanguage.ar: ('Arabic · RTL', 'أشياء تستحق حياة ثانية'),
    AppLanguage.fr: ('French', 'Les objets méritent une seconde vie.'),
    AppLanguage.en: ('English', 'Things deserve a second life.'),
  };

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final current = context.select<AppSettingsController, AppLanguage>((c) => c.language);
    return EdPage(
      before: const [SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter, 0), child: _Steps(current: 1)))],
      headline: s.languageHeadline,
      body: s.languageBody,
      bottomBar: EdBottomBar(children: [Expanded(child: EdButton(label: s.continueLabel, trailingIcon: AppIcons.arrow, expand: true, onPressed: () => context.push(Routes.preferences)))]),
      children: [
        for (final lang in [AppLanguage.ar, AppLanguage.fr, AppLanguage.en])
          Pressable(
            onTap: () => context.read<AppSettingsController>().setLanguage(lang),
            selected: lang == current,
            semanticLabel: '${lang.nativeName}, ${_samples[lang]!.$1}',
            scale: .99,
            child: ExcludeSemantics(
              child: AnimatedContainer(
                duration: EdMotion.of(context, EdMotion.fast),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                decoration: BoxDecoration(
                  color: lang == current ? ed.c.inverse : ed.c.surface,
                  borderRadius: BorderRadius.circular(EdRadius.image),
                  border: Border.all(color: lang == current ? ed.c.inverse : ed.c.line),
                ),
                child: Builder(builder: (context) {
                  final fg = lang == current ? ed.c.onInverse : ed.c.ink;
                  final family = lang.isRtl ? AppFonts.arabic : AppFonts.editorial;
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Text(lang.nativeName, textDirection: lang.direction, style: ed.t.headline.copyWith(fontFamily: family, color: fg)),
                      const Spacer(),
                      if (lang == current) AppIcon(AppIcons.check, size: 18, color: fg),
                    ]),
                    const SizedBox(height: 8),
                    Text(_samples[lang]!.$2, textDirection: lang.direction, style: ed.t.body.copyWith(fontFamily: family, color: fg.withValues(alpha: .75))),
                    const SizedBox(height: 6),
                    Text(ed.upper(_samples[lang]!.$1), style: ed.t.index.copyWith(color: fg.withValues(alpha: .55))),
                  ]);
                }),
              ),
            ),
          ),
      ],
    );
  }
}

/// Step 2: categories, size, budget and wilaya feed "Picked for you".
class EdPreferencesScreen extends StatefulWidget {
  const EdPreferencesScreen({super.key});

  @override
  State<EdPreferencesScreen> createState() => _EdPreferencesScreenState();
}

class _EdPreferencesScreenState extends State<EdPreferencesScreen> {
  static const _sizes = ['XS', 'S', 'M', 'L', 'XL'];
  bool _showCategoryError = false;

  void _continue() {
    if (context.read<SessionController>().categories.isEmpty) {
      setState(() => _showCategoryError = true);
      return;
    }
    context.read<SessionController>().confirmPreferences();
    // A page about the permission is for those who can still answer it.
    if (context.isLive && context.read<PhoneNotifications>().permission != PhonePermission.notAsked) return context.go(Routes.home);
    context.push(Routes.notificationPermission);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final session = context.watch<SessionController>();
    final ref = context.read<ReferenceRepository>();
    final wilaya = ref.wilaya(session.wilayaId);
    return EdPage(
      trailing: [EdLabelButton(label: s.skip, onTap: () => context.go(Routes.home))],
      before: const [SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter, 0), child: _Steps(current: 2)))],
      headline: s.prefsHeadline,
      body: s.prefsBody,
      bottomBar: EdBottomBar(children: [Expanded(child: EdButton(label: s.buildMyFeed, trailingIcon: AppIcons.arrow, expand: true, onPressed: _continue))]),
      children: [
        EdSectionLabel(s.categoriesLabel, index: '01', top: 0),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final cat in ref.categories.where((x) => x.id != 'other'))
            EdChip(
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
          const SizedBox(height: EdSpace.sm),
          Semantics(liveRegion: true, child: Text(s.pickOneCategory, style: ed.t.small.copyWith(color: ed.c.error))),
        ],
        EdSectionLabel(s.clothingSize, index: '02'),
        Row(children: [
          for (final size in _sizes) ...[
            Pressable(
              onTap: () => session.setSize(size),
              selected: session.size == size,
              semanticLabel: size,
              scale: .92,
              child: AnimatedContainer(
                duration: EdMotion.of(context, EdMotion.fast),
                width: 48,
                height: 48,
                margin: const EdgeInsetsDirectional.only(end: 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: session.size == size ? ed.c.inverse : ed.c.surface,
                  border: Border.all(color: session.size == size ? ed.c.inverse : ed.c.line),
                ),
                alignment: Alignment.center,
                child: Text(size, style: ed.t.small.copyWith(fontWeight: FontWeight.w600, color: session.size == size ? ed.c.onInverse : ed.c.ink)),
              ),
            ),
          ],
        ]),
        EdSectionLabel(s.budget, index: '03'),
        Text(
          '${Formatters.amount(session.budget.start.round())} – ${Formatters.amount(session.budget.end.round())} ${s.currency}',
          style: ed.t.priceLarge.copyWith(fontSize: 28),
        ),
        PriceRangeSlider(
          values: session.budget,
          min: 0,
          max: SearchFilters.maxPriceLimit.toDouble(),
          divisions: SearchFilters.maxPriceLimit ~/ SearchFilters.priceStep,
          onChanged: session.setBudget,
        ),
        EdSectionLabel(s.yourWilaya, index: '04'),
        EdRow(
          leading: AppIcon(AppIcons.pin, size: 18, color: ed.c.ink),
          title: '${wilaya.code} · ${context.loc(wilaya.name)}',
          semanticLabel: '${s.yourWilaya}: ${context.loc(wilaya.name)}',
          chevron: true,
          divider: false,
          onTap: () async {
            final id = await showWilayaSheet(context, selectedId: session.wilayaId);
            if (id != null) session.setWilaya(id);
          },
        ),
      ],
    );
  }
}

/// Step 3: notification permission, asked with a preview of what arrives.
class EdNotificationPermissionScreen extends StatelessWidget {
  const EdNotificationPermissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    // "Allow" shows the phone's own dialog; whatever the answer, the app
    // goes on, and Settings can change it later.
    Future<void> answer(bool allowed) async {
      if (!context.isLive) context.read<AppSettingsController>().setNotificationsAllowed(allowed);
      if (context.isLive && allowed) await context.read<PhoneNotifications>().request();
      if (context.mounted) context.go(Routes.home);
    }

    final previews = context.isLive ? [
      (AppIcons.tag, s.previewOffer, '', EdPalette.lilac),
      (AppIcons.chat, s.previewMessage, '', EdPalette.powder),
      (AppIcons.priceDrop, s.previewPriceDrop, '', EdPalette.butter),
    ] : [
      (AppIcons.tag, s.permPreview1, '21:04', EdPalette.lilac),
      (AppIcons.spark, s.permPreview2, '19:30', EdPalette.powder),
      (AppIcons.priceDrop, s.permPreview3, '12:02', EdPalette.butter),
    ];
    return EdPage(
      showBack: false,
      before: const [SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, EdSpace.lg), child: _Steps(current: 3)))],
      headline: s.permHeadline,
      body: s.permBody,
      bottomBar: EdBottomBar(children: [
        Expanded(child: EdButton(label: s.notNow, style: EdButtonStyle.outline, expand: true, onPressed: () => answer(false))),
        Expanded(child: EdButton(label: s.allowNotifications, expand: true, onPressed: () => answer(true))),
      ]),
      children: [
        ExcludeSemantics(
          child: Column(children: [
            for (var i = 0; i < previews.length; i++)
              EdEntrance(
                delay: i + 1,
                child: Opacity(
                  opacity: 1 - i * .2,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: ed.c.surface, borderRadius: BorderRadius.circular(EdRadius.image), border: Border.all(color: ed.c.line)),
                    child: Row(children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: previews[i].$4, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: AppIcon(previews[i].$1, size: 17, color: EdPalette.ink),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('ITERRA', style: ed.t.index),
                          Text(previews[i].$2, style: ed.t.body.copyWith(color: ed.c.ink)),
                        ]),
                      ),
                      Text(previews[i].$3, style: ed.t.index),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ],
    );
  }
}
