import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/mock/mock_curation.dart';
import '../../../data/models/reference_data.dart';
import '../../../data/reference/category_catalog.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../features/search/presentation/controllers/listing_search_controller.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_photo.dart';
import '../../../app/app_mode.dart';

/// Categories as a stack of oversized words: the selected one dark with an
/// arrow, the others faded. Right below the selected word, in a space of
/// their own: its sections, photographs of what sells there and small
/// counts. Tap a word to select it, tap it again (or the button) to browse
/// its results, tap a section to browse that section.
class EdCategoriesScreen extends StatefulWidget {
  const EdCategoriesScreen({super.key});

  @override
  State<EdCategoriesScreen> createState() => _EdCategoriesScreenState();
}

class _EdCategoriesScreenState extends State<EdCategoriesScreen> {
  static const _row = 58.0;
  int _selected = 0;

  void _browse(String id, {String? section}) {
    context.read<ListingSearchController>().browseCategory(id, subcategoryId: section);
    context.push(Routes.results);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final cats = context.read<ReferenceRepository>().categories;
    final cat = cats[_selected];
    return EdScaffold(
      bottomBar: EdBottomBar(children: [
        Expanded(child: EdButton(label: '${s.edBrowse} · ${context.loc(cat.label)}', trailingIcon: AppIcons.forward, expand: true, onPressed: () => _browse(cat.id))),
      ]),
      slivers: [
        SliverToBoxAdapter(child: EdTopBar(leading: const EdBackButton(), title: s.categoriesTitle)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, EdSpace.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < cats.length; i++) ...[
                _Word(
                  label: context.loc(cats[i].label),
                  selected: i == _selected,
                  height: _row,
                  onTap: () => i == _selected ? _browse(cats[i].id) : setState(() => _selected = i),
                ),
                AnimatedSize(
                  duration: EdMotion.of(context, EdMotion.medium),
                  curve: EdMotion.ease,
                  alignment: Alignment.topCenter,
                  child: i == _selected
                      ? _CategoryPanel(category: cats[i], onSection: (id) => _browse(cats[i].id, section: id))
                      : const SizedBox(width: double.infinity),
                ),
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

/// What opens under the selected category.
class _CategoryPanel extends StatelessWidget {
  const _CategoryPanel({required this.category, required this.onSection});
  final Category category;
  final ValueChanged<String> onSection;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final live = context.isLive;
    final items = context.watch<ListingRepository>().all.where((l) => l.categoryId == category.id && (!live || l.isActive || l.isReserved)).toList();
    final photos = items.take(3).toList();
    final active = items.where((l) => l.isActive).length;
    final budget = items.where((l) => l.isActive && l.price <= MockCuration.budgetLimit).length;
    final count = ed.t.index.copyWith(color: ed.c.ink);
    return Padding(
      padding: const EdgeInsets.only(top: EdSpace.xs, bottom: EdSpace.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final x in CategoryCatalog.of(category.id).subcategories) EdChip(label: context.loc(x.label), onTap: () => onSection(x.id)),
        ]),
        const SizedBox(height: EdSpace.md),
        if (photos.isNotEmpty) ...[
          Row(children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: EdSpace.sm),
              Expanded(child: i < photos.length ? EdPhoto(listing: photos[i], aspectRatio: .95, radius: EdRadius.image, showStatus: false) : const SizedBox.shrink()),
            ],
          ]),
          const SizedBox(height: EdSpace.sm),
        ],
        Wrap(spacing: EdSpace.lg, runSpacing: 2, children: [
          Text('${ed.upper(s.items)}: ${Formatters.amount(live ? items.length : category.count)}', style: count),
          Text('${ed.upper(s.tabActive)}: $active', style: count),
          Text('${ed.upper(s.under)} ${Formatters.amount(MockCuration.budgetLimit)}: $budget', style: count),
        ]),
      ]),
    );
  }
}

class _Word extends StatelessWidget {
  const _Word({required this.label, required this.selected, required this.height, required this.onTap});
  final String label;
  final bool selected;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Pressable(
      onTap: onTap,
      selected: selected,
      scale: .98,
      semanticLabel: label,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: AnimatedDefaultTextStyle(
              duration: EdMotion.of(context, EdMotion.medium),
              curve: EdMotion.ease,
              style: ed.t.display.copyWith(fontSize: 46, color: selected ? ed.c.ink : ed.c.ghost),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                AnimatedSize(
                  duration: EdMotion.of(context, EdMotion.medium),
                  curve: EdMotion.ease,
                  child: selected
                      ? Padding(padding: const EdgeInsetsDirectional.only(end: 10), child: AppIcon(AppIcons.arrow, size: 34, color: ed.c.ink, strokeWidth: 1.6))
                      : const SizedBox.shrink(),
                ),
                Text(label.toLowerCase()),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
