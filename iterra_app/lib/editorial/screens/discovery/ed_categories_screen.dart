import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/mock/mock_curation.dart';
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
/// arrow, the others faded, photographs of the selected category floating
/// over the type, small counts beside it. Tap a word to select it, tap it
/// again (or the button) to browse its results.
class EdCategoriesScreen extends StatefulWidget {
  const EdCategoriesScreen({super.key});

  @override
  State<EdCategoriesScreen> createState() => _EdCategoriesScreenState();
}

class _EdCategoriesScreenState extends State<EdCategoriesScreen> {
  static const _row = 58.0;
  int _selected = 0;

  void _browse(String id) {
    context.read<ListingSearchController>().browseCategory(id);
    context.push(Routes.results);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final cats = context.read<ReferenceRepository>().categories;
    final repo = context.watch<ListingRepository>();
    final cat = cats[_selected];
    final live = context.isLive;
    final inCat = repo.all.where((l) => l.categoryId == cat.id && (!live || l.isActive || l.isReserved)).toList();
    final photos = inCat.take(3).toList();
    final active = inCat.where((l) => l.isActive).length;
    final budget = inCat.where((l) => l.isActive && l.price <= MockCuration.budgetLimit).length;
    return EdScaffold(
      bottomBar: EdBottomBar(children: [
        Expanded(child: EdButton(label: '${s.edBrowse} · ${context.loc(cat.label)}', trailingIcon: AppIcons.forward, expand: true, onPressed: () => _browse(cat.id))),
      ]),
      slivers: [
        SliverToBoxAdapter(child: EdTopBar(leading: const EdBackButton(), title: s.categoriesTitle)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, 0),
            child: LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth;
              final top = (_selected * _row - 30).clamp(0.0, cats.length * _row - 200);
              return SizedBox(
                height: cats.length * _row + 40,
                child: Stack(clipBehavior: Clip.none, children: [
                  Column(children: [
                    for (var i = 0; i < cats.length; i++)
                      _Word(
                        label: context.loc(cats[i].label),
                        selected: i == _selected,
                        height: _row,
                        onTap: () => i == _selected ? _browse(cats[i].id) : setState(() => _selected = i),
                      ),
                  ]),
                  // Photographs of the selected category, laid over the words.
                  for (var p = 0; p < photos.length; p++)
                    AnimatedPositionedDirectional(
                      key: ValueKey('photo-$p'),
                      duration: EdMotion.of(context, EdMotion.medium),
                      curve: EdMotion.ease,
                      top: top + const [0.0, 92.0, 150.0][p],
                      end: const [0.0, 0.34, 0.12][p] * w,
                      width: const [0.3, 0.27, 0.2][p] * w,
                      child: IgnorePointer(
                        child: AnimatedSwitcher(
                          duration: EdMotion.of(context, EdMotion.medium),
                          child: KeyedSubtree(
                            key: ValueKey('${cat.id}-$p'),
                            child: EdPhoto(listing: photos[p], aspectRatio: p == 1 ? 1 : .85, radius: EdRadius.image, showStatus: false),
                          ),
                        ),
                      ),
                    ),
                  // Small counts beside the selected word.
                  AnimatedPositionedDirectional(
                    duration: EdMotion.of(context, EdMotion.medium),
                    curve: EdMotion.ease,
                    top: top + 0.26 * w / .85 + 0.27 * w + 30,
                    end: 0,
                    child: IgnorePointer(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('${ed.upper(s.items)}: ${Formatters.amount(live ? inCat.length : cat.count)}', style: ed.t.index.copyWith(color: ed.c.ink)),
                        Text('${ed.upper(s.tabActive)}: $active', style: ed.t.index.copyWith(color: ed.c.ink)),
                        Text('${ed.upper(s.under)} ${Formatters.amount(MockCuration.budgetLimit)}: $budget', style: ed.t.index.copyWith(color: ed.c.ink)),
                      ]),
                    ),
                  ),
                ]),
              );
            }),
          ),
        ),
      ],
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
