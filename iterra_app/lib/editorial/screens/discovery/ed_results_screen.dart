import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/listing.dart';
import '../../../data/reference/category_catalog.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../features/search/presentation/controllers/listing_search_controller.dart';
import '../../../features/search/presentation/widgets/filters_sheet.dart';
import '../../../features/search/presentation/widgets/search_labels.dart';
import '../../../features/search/presentation/widgets/sort_sheet.dart';
import '../../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_products.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// Results: the query as a headline with its count in brackets, active
/// filters as removable chips, sort and save, then an asymmetric mosaic of
/// photographs (or a list). Filters, sort and save use the same controller
/// and sheets as the original results screen.
class EdResultsScreen extends StatefulWidget {
  const EdResultsScreen({super.key, this.gridLayout = true});
  final bool gridLayout;

  @override
  State<EdResultsScreen> createState() => _EdResultsScreenState();
}

class _EdResultsScreenState extends State<EdResultsScreen> {
  late bool _grid = widget.gridLayout;

  void _save(String label) {
    final s = context.stringsNow;
    final ref = context.read<ReferenceRepository>();
    final f = context.read<ListingSearchController>().filters;
    final parts = <String>[
      if (f.categoryId != null) s.of(ref.category(f.categoryId!).label),
      for (final (label, _) in f.detailLabels(s, context.read<ListingSearchController>())) label,
      if (f.hasPriceFilter) '${Formatters.amount(f.minPrice)}–${Formatters.amount(f.maxPrice)}',
      for (final c in f.conditions) s.of(c.label),
      for (final w in f.wilayas) s.of(ref.wilaya(w).name),
    ];
    final saved = context.read<ListingSearchController>().saveCurrentSearch(label: label, summary: parts.isEmpty ? s.allObjects : parts.join(' · '));
    AppToast.show(context, saved ? (context.isLive ? s.searchSavedLive : s.searchSaved) : s.searchAlreadySaved, icon: AppIcons.bell);
  }

  Future<void> _chooseWilaya() async {
    final search = context.read<ListingSearchController>();
    final id = await showWilayaSheet(context, selectedId: '');
    if (id != null) search.setFilters(search.filters.copyWith(wilayas: {id}));
  }

  void _open(Listing l) => context.push(Routes.product(l.id));

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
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
    return EdScaffold(
      slivers: [
        SliverToBoxAdapter(
          child: EdTopBar(
            leading: const EdBackButton(),
            trailing: [
              EdCircleButton(icon: AppIcons.search, semanticLabel: s.search, onPressed: () => context.push(Routes.searchFromResults)),
              const SizedBox(width: 4),
              EdCircleButton(icon: AppIcons.filter, style: EdCircleStyle.inverse, semanticLabel: s.filters, onPressed: () => showFiltersSheet(context)),
            ],
          ),
        ),
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, 0),
            child: Semantics(
              header: true,
              liveRegion: true,
              label: '$label, ${results.length} ${s.results(results.length)}',
              excludeSemantics: true,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(label.toLowerCase(), style: ed.t.display, maxLines: 3, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                Text('(${results.length})', style: ed.t.headline.copyWith(fontWeight: FontWeight.w300, color: ed.c.ink3)),
              ]),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.lg)),
        if (f.categoryId != null && f.subcategoryId == null) ...[
          SliverToBoxAdapter(
            child: EdChipRow(children: [
              for (final x in CategoryCatalog.of(f.categoryId!).subcategories) EdChip(label: context.loc(x.label), onTap: () => search.setSubcategory(x.id)),
            ]),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: EdSpace.xs)),
        ],
        SliverToBoxAdapter(
          child: EdChipRow(children: [
            for (final (text, remove) in active) EdChip(label: text, selected: true, removable: true, onTap: remove),
            if (f.wilayas.isEmpty) EdChip(label: s.wilaya, icon: AppIcons.pin, onTap: _chooseWilaya),
            EdChip(label: f.sort.short(s), icon: AppIcons.sort, onTap: () => showSortSheet(context)),
            EdChip(label: s.saveSearch, icon: AppIcons.bell, onTap: () => _save(label)),
          ]),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter - 6, EdSpace.sm),
            child: Row(children: [
              Expanded(child: EdLabel('${results.length} ${s.results(results.length)}', color: ed.c.ink3)),
              EdLabelButton(
                label: _grid ? s.listView : s.gridView,
                icon: _grid ? AppIcons.list : AppIcons.grid,
                onTap: () => setState(() => _grid = !_grid),
              ),
            ]),
          ),
        ),
        if (results.isEmpty)
          SliverToBoxAdapter(
            child: EdEmptyState(
              kicker: s.noMatchMeta,
              title: s.noMatchTitle,
              body: context.isLive ? s.noMatchLive : s.noMatchBody,
              actions: [
                EdButton(label: s.resetFilters, height: 46, onPressed: search.resetFilters),
                EdButton(label: context.isLive ? s.saveSearch : s.alertMe, icon: AppIcons.bell, style: EdButtonStyle.outline, height: 46, onPressed: () => _save(label)),
              ],
            ),
          )
        else if (_grid)
          SliverToBoxAdapter(child: EdMosaic(listings: results, showFavourite: true, onOpen: _open))
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            sliver: SliverList.builder(
              itemCount: results.length,
              itemBuilder: (_, i) => EdLine(listing: results[i], onTap: () => _open(results[i])),
            ),
          ),
      ],
    );
  }
}
