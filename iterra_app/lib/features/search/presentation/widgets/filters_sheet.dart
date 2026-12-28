import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/models/reference_data.dart';
import '../../../../data/models/search_filters.dart';
import '../../../../data/reference/category_catalog.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/options_sheet.dart';
import '../../../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/field_label.dart';
import '../../../../shared/widgets/inputs/price_range_slider.dart';
import '../controllers/listing_search_controller.dart';

/// Filters sheet with a live result count. Returns true when applied.
Future<bool> showFiltersSheet(BuildContext context) async =>
    await showAppSheet<bool>(context, builder: (_) => const _FiltersSheet()) ?? false;

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet();

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late SearchFilters _f = context.read<ListingSearchController>().filters;

  void _update(SearchFilters f) => setState(() => _f = f);

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final ref = context.read<ReferenceRepository>();
    final count = context.read<ListingSearchController>().countFor(_f);
    final spec = _f.categoryId == null ? null : CategoryCatalog.of(_f.categoryId!);
    final shownWilayas = ref.wilayas.take(7).map((w) => w.id).toSet()..addAll(_f.wilayas);
    return AppSheetFrame(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(s.filters, style: t.title2)),
          AppButton.text(label: s.reset, onPressed: () => _update(SearchFilters(query: _f.query, sort: _f.sort))),
        ]),
        const SizedBox(height: AppSpacing.lg),
        FieldLabel(s.category),
        const SizedBox(height: AppSpacing.sm),
        ChipWrap(children: [
          AppChip(label: s.all, selected: _f.categoryId == null, onTap: () => _update(_f.withCategory(null))),
          for (final c in ref.categories) AppChip(label: context.loc(c.label), selected: _f.categoryId == c.id, onTap: () => _update(_f.withCategory(c.id))),
        ]),
        if (spec != null) ...[
          const SizedBox(height: AppSpacing.xl),
          FieldLabel(context.loc(spec.sectionLabel)),
          const SizedBox(height: AppSpacing.sm),
          ChipWrap(children: [
            AppChip(label: s.all, selected: _f.subcategoryId == null, onTap: () => _update(_f.withSubcategory(null))),
            for (final x in spec.subcategories)
              AppChip(label: context.loc(x.label), selected: _f.subcategoryId == x.id, onTap: () => _update(_f.withSubcategory(x.id))),
          ]),
          const SizedBox(height: AppSpacing.sm),
          for (final a in _f.availableAttributes)
            if (a.input == AttributeInput.text || a.filterOptions(_f.attributes).isNotEmpty) _AttributeRow(attribute: a, filters: _f, onChanged: _update),
        ],
        const SizedBox(height: AppSpacing.xxl),
        FieldLabel(
          s.price,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            PriceText(_f.minPrice, showCurrency: false),
            Text(' – ', style: t.caption),
            PriceText(_f.maxPrice),
            if (!_f.hasMaxPrice) Text('+', style: t.caption),
          ]),
        ),
        const SizedBox(height: AppSpacing.sm),
        PriceRangeSlider(
          values: RangeValues(math.min(_f.minPrice, _f.maxPrice).toDouble(), _f.maxPrice.toDouble()),
          min: 0,
          max: _f.priceCeiling.toDouble(),
          divisions: SearchFilters.maxPriceLimit ~/ SearchFilters.priceStep,
          onChanged: (v) => _update(_f.copyWith(minPrice: v.start.round(), maxPrice: v.end.round())),
        ),
        const SizedBox(height: AppSpacing.xl),
        FieldLabel(s.condition),
        const SizedBox(height: AppSpacing.sm),
        ChipWrap(children: [
          for (final c in ItemCondition.values)
            AppChip(
              label: context.loc(c.label),
              selected: _f.conditions.contains(c),
              onTap: () {
                final set = {..._f.conditions};
                set.contains(c) ? set.remove(c) : set.add(c);
                _update(_f.copyWith(conditions: set));
              },
            ),
        ]),
        const SizedBox(height: AppSpacing.xxl),
        FieldLabel(s.wilaya),
        const SizedBox(height: AppSpacing.sm),
        ChipWrap(children: [
          for (final id in shownWilayas)
            AppChip(
              label: context.loc(ref.wilaya(id).name),
              selected: _f.wilayas.contains(id),
              onTap: () {
                final set = {..._f.wilayas};
                set.contains(id) ? set.remove(id) : set.add(id);
                _update(_f.copyWith(wilayas: set));
              },
            ),
          AppChip(
            label: s.allWilayas,
            onTap: () async {
              final id = await showWilayaSheet(context, selectedId: _f.wilayas.isEmpty ? '' : _f.wilayas.first);
              if (id != null) _update(_f.copyWith(wilayas: {..._f.wilayas, id}));
            },
          ),
        ]),
        const SizedBox(height: AppSpacing.huge),
        Semantics(
          liveRegion: true,
          child: AppButton.primary(
            label: count > 0 ? s.showResults(count) : s.noResultsLoosen,
            expand: true,
            onPressed: () {
              context.read<ListingSearchController>().setFilters(_f);
              Navigator.of(context).pop(true);
            },
          ),
        ),
      ]),
    );
  }
}

/// One attribute of the category: its name and what is picked, opening the
/// list of values (or a text field, for an author or a model).
class _AttributeRow extends StatelessWidget {
  const _AttributeRow({required this.attribute, required this.filters, required this.onChanged});
  final CategoryAttribute attribute;
  final SearchFilters filters;
  final ValueChanged<SearchFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final a = attribute;
    final label = context.loc(a.label);
    final picked = filters.attributes[a.key] ?? const <String>{};
    final value = picked.isEmpty ? s.anyValue : picked.map((v) => context.loc(a.textOf(v))).join(', ');
    return ListRow(
      title: label,
      semanticLabel: '$label: $value',
      dense: true,
      showChevron: true,
      trailing: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .42),
        child: Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: picked.isEmpty ? context.text.caption : context.text.caption.copyWith(color: context.colors.textPrimary, fontWeight: FontWeight.w600),
        ),
      ),
      onTap: () async {
        if (a.input == AttributeInput.text) {
          final typed = await showTextFilterSheet(context, title: label, value: picked.firstOrNull ?? '', placeholder: a.placeholder);
          if (typed != null) onChanged(filters.withAttribute(a.key, {if (typed.isNotEmpty) typed}));
          return;
        }
        await showMultiOptionSheet(
          context,
          title: label,
          options: a.filterOptions(filters.attributes),
          selected: picked,
          onChanged: (v) => onChanged(filters.withAttribute(a.key, v)),
        );
      },
    );
  }
}
