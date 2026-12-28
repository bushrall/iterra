import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/reference/category_catalog.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/cards/listing_grid_row.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/search_pill.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../controllers/listing_search_controller.dart';
import '../widgets/filters_sheet.dart';
import '../widgets/search_labels.dart';
import '../widgets/sort_sheet.dart';

/// Search results with removable filter chips, sort, grid/list toggle,
/// save-search alert and an empty state that offers ways out.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key, this.gridLayout = true});
  final bool gridLayout;

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  late bool _grid = widget.gridLayout;

  void _save(BuildContext context, String label) {
    final s = context.stringsNow;
    final f = context.read<ListingSearchController>().filters;
    final parts = <String>[
      if (f.categoryId != null) s.of(context.read<ReferenceRepository>().category(f.categoryId!).label),
      for (final (label, _) in f.detailLabels(s, context.read<ListingSearchController>())) label,
      if (f.hasPriceFilter) '${Formatters.amount(f.minPrice)}–${Formatters.amount(f.maxPrice)}',
      for (final c in f.conditions) s.of(c.label),
      for (final w in f.wilayas) s.of(context.read<ReferenceRepository>().wilaya(w).name),
    ];
    final saved = context.read<ListingSearchController>().saveCurrentSearch(label: label, summary: parts.isEmpty ? s.allObjects : parts.join(' · '));
    AppToast.show(context, saved ? s.searchSaved : s.searchAlreadySaved, icon: AppIcons.bell);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final search = context.watch<ListingSearchController>();
    final ref = context.read<ReferenceRepository>();
    final f = search.filters;
    final results = search.results;
    final label = f.query.isNotEmpty ? f.query : f.sectionLabel(s) ?? (f.categoryId != null ? context.loc(ref.category(f.categoryId!).label) : s.allObjects);
    final active = <(String, VoidCallback)>[
      if (f.categoryId != null) (context.loc(ref.category(f.categoryId!).label), search.clearCategory),
      ...f.detailLabels(s, search),
      if (f.hasPriceFilter) ('${Formatters.amount(f.minPrice)}–${Formatters.amount(f.maxPrice)}', search.clearPrice),
      for (final c in f.conditions) (context.loc(c.label), () => search.removeCondition(c)),
      for (final w in f.wilayas) (context.loc(ref.wilaya(w).name), () => search.removeWilaya(w)),
    ];
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(
          titleWidget: SearchPill(placeholder: label, value: label, height: 46, onTap: () => context.push(Routes.searchFromResults)),
          actions: [
            AppIconButton(
              icon: AppIcons.filter,
              semanticLabel: s.filters,
              onPressed: () => showFiltersSheet(context),
            ),
          ],
        ),
        const SliverToBoxAdapter(child: OfflineStrip()),
        if (f.categoryId != null && f.subcategoryId == null)
          SliverToBoxAdapter(
            child: ChipScroller(children: [
              for (final x in CategoryCatalog.of(f.categoryId!).subcategories) AppChip(label: context.loc(x.label), onTap: () => search.setSubcategory(x.id)),
            ]),
          ),
        SliverToBoxAdapter(
          child: ChipScroller(children: [
            for (final (text, remove) in active) AppChip(label: text, selected: true, removable: true, onTap: remove),
            AppChip(label: f.sort.short(s), icon: AppIcons.sort, onTap: () => showSortSheet(context)),
          ]),
        ),
        SliverPad(
          top: AppSpacing.lg,
          child: Row(children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '${results.length} ', style: t.numOf(t.small)),
                  TextSpan(text: s.results(results.length), style: t.small),
                ])),
              ),
            ),
            AppChip(label: s.saveSearch, icon: AppIcons.bell, height: 32, onTap: () => _save(context, label)),
            const SizedBox(width: AppSpacing.xs),
            AppIconButton(
              icon: _grid ? AppIcons.grid : AppIcons.list,
              style: AppIconButtonStyle.ghost,
              size: 36,
              semanticLabel: _grid ? s.listView : s.gridView,
              onPressed: () => setState(() => _grid = !_grid),
            ),
          ]),
        ),
        if (results.isEmpty)
          SliverToBoxAdapter(
            child: StateView(
              meta: s.noMatchMeta,
              title: s.noMatchTitle,
              body: s.noMatchBody,
              actions: [
                AppButton.primary(label: s.resetFilters, size: AppButtonSize.small, onPressed: search.resetFilters),
                AppButton.secondary(label: s.alertMe, icon: AppIcons.bell, size: AppButtonSize.small, onPressed: () => _save(context, label)),
              ],
            ),
          )
        else if (_grid)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
            sliver: SliverList.builder(
              itemCount: ListingGridRow.rowCount(results.length),
              itemBuilder: (context, row) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: ListingGridRow(
                  left: results[row * 2],
                  right: row * 2 + 1 < results.length ? results[row * 2 + 1] : null,
                  onOpen: (l) => _open(context, l),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
            sliver: SliverList.builder(
              itemCount: results.length,
              itemBuilder: (context, i) => CatalogueLine(listing: results[i], onTap: () => _open(context, results[i])),
            ),
          ),
      ],
    );
  }

  void _open(BuildContext context, Listing l) => context.push(Routes.product(l.id));
}
