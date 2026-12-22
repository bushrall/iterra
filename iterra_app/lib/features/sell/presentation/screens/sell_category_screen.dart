import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../controllers/sell_controller.dart';

/// Sell tab: a calm start. Pick what, then a guided form for that category.
class SellCategoryScreen extends StatelessWidget {
  const SellCategoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final sell = context.watch<SellController>();
    final cats = context.read<ReferenceRepository>().categories;
    return AppScaffold(
      hasDock: true,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverPad(
          top: AppSpacing.md,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('${s.newListing} · ${Formatters.catalogue(sell.nextCatalogueNo)}', style: t.meta)),
              AppLinkButton(label: s.draftsCount(sell.savedDrafts.length), onPressed: () => context.go('${Routes.me}?tab=drafts')),
            ]),
            const SizedBox(height: AppSpacing.md),
            Semantics(header: true, child: AccentText(s.sellHeadline, style: t.display1)),
            const SizedBox(height: AppSpacing.sm),
            Text(s.sellBody, style: t.body),
            const SizedBox(height: AppSpacing.lg),
            for (final cat in cats)
              Builder(builder: (context) {
                final tint = c.tint(CategoryTint.of(cat.tint));
                return ListRow(
                  title: context.loc(cat.label),
                  subtitle: context.loc(cat.sellHint),
                  showChevron: true,
                  leading: Container(
                    width: 42,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint.top, tint.bottom]),
                      boxShadow: AppShadows.directional(c),
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(cat.icon, size: 20, color: tint.icon),
                  ),
                  onTap: () {
                    context.read<SellController>().startDraft(cat.id);
                    context.push(Routes.sellForm);
                  },
                );
              }),
          ]),
        ),
      ],
    );
  }
}
