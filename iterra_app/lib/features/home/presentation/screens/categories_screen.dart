import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../search/presentation/controllers/listing_search_controller.dart';

/// A typographic index of categories, not an icon grid.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final c = context.colors;
    final cats = context.read<ReferenceRepository>().categories;
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(title: s.categoriesTitle),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          sliver: SliverList.list(children: [
            for (final cat in cats)
              Builder(builder: (context) {
                final tint = c.tint(CategoryTint.of(cat.tint));
                return ListRow(
                  title: context.loc(cat.label),
                  titleStyle: context.text.productName,
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint.top, tint.bottom]),
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(cat.icon, size: 20, color: tint.icon),
                  ),
                  trailing: NumText(Formatters.amount(cat.count), style: context.text.caption),
                  showChevron: true,
                  onTap: () {
                    context.read<ListingSearchController>().browseCategory(cat.id);
                    context.push(Routes.results);
                  },
                );
              }),
          ]),
        ),
      ],
    );
  }
}
