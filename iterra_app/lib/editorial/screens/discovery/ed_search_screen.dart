import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../features/search/presentation/controllers/listing_search_controller.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_text.dart';

/// Search as an index: a large type field, recent queries, saved searches
/// and categories as numbered lists of words. Same controller and actions
/// as the original search screen.
class EdSearchScreen extends StatefulWidget {
  const EdSearchScreen({super.key, this.returnToResults = false});
  final bool returnToResults;

  @override
  State<EdSearchScreen> createState() => _EdSearchScreenState();
}

class _EdSearchScreenState extends State<EdSearchScreen> {
  late final TextEditingController _q = TextEditingController(text: context.read<ListingSearchController>().filters.query);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _run(String query) {
    context.read<ListingSearchController>().searchFor(query);
    _showResults();
  }

  void _showResults() => widget.returnToResults && context.canPop() ? context.pop() : context.push(Routes.results);

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final search = context.watch<ListingSearchController>();
    final cats = context.read<ReferenceRepository>().categories;
    return EdScaffold(
      bottomBar: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _q,
        builder: (context, v, _) => v.text.trim().isEmpty
            ? const SizedBox.shrink()
            : EdBottomBar(children: [Expanded(child: EdButton(label: s.seeResults, square: true, expand: true, onPressed: () => _run(_q.text)))]),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xs, EdSpace.gutter - 6, 0),
            child: Row(children: [
              EdLabelButton(label: s.cancel, onTap: () => context.canPop() ? context.pop() : context.go(Routes.home)),
              const Spacer(),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _q,
                builder: (context, v, _) => v.text.isEmpty
                    ? const SizedBox(height: 44)
                    : EdLabelButton(label: s.clear, color: ed.c.ink3, onTap: _q.clear),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
            child: TextField(
              controller: _q,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: _run,
              style: ed.t.display.copyWith(fontSize: 38),
              cursorColor: ed.c.ink,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: s.search,
                hintStyle: ed.t.display.copyWith(fontSize: 38, color: ed.c.ghost),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, 6, EdSpace.gutter, 0),
            child: Text(s.searchPlaceholder, style: ed.t.small.copyWith(color: ed.c.ink3)),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.lg)),
        const SliverToBoxAdapter(child: EdRule()),
        if (search.recentQueries.isNotEmpty) ...[
          SliverToBoxAdapter(child: EdIndexHeader(index: '01', title: s.recent, actionLabel: s.clear, onTap: search.clearRecent, padding: _header)),
          SliverToBoxAdapter(
            child: _WordList(items: [for (final q in search.recentQueries) (q, null, () => _run(q))]),
          ),
        ],
        SliverToBoxAdapter(
          child: EdIndexHeader(index: '02', title: s.savedSearches, actionLabel: s.manage, onTap: () => context.go('${Routes.saved}?tab=searches'), padding: _header),
        ),
        SliverToBoxAdapter(
          child: _WordList(items: [
            for (final ss in search.savedSearches)
              (
                ss.query,
                search.newMatches(ss) > 0 ? '+${search.newMatches(ss)}' : null,
                () {
                  context.read<ListingSearchController>().runSaved(ss);
                  _showResults();
                },
              ),
          ]),
        ),
        SliverToBoxAdapter(child: EdIndexHeader(index: '03', title: s.browse, padding: _header)),
        SliverToBoxAdapter(
          child: _WordList(
            small: true,
            items: [
              for (final c in cats)
                (
                  context.loc(c.label),
                  null,
                  () {
                    context.read<ListingSearchController>().browseCategory(c.id);
                    _showResults();
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  static const _header = EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xl, EdSpace.gutter - 8, 4);
}

/// Words in large type, each a link, with an optional superscript note.
class _WordList extends StatelessWidget {
  const _WordList({required this.items, this.small = false});
  final List<(String, String?, VoidCallback)> items;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final style = small ? ed.t.lead.copyWith(fontSize: 19, height: 1.2) : ed.t.title.copyWith(fontSize: 26);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: EdSpace.gutter + 34, end: EdSpace.gutter),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (label, note, onTap) in items)
          Pressable(
            onTap: onTap,
            scale: .98,
            semanticLabel: note == null ? label : '$label, $note',
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: small ? 7 : 5),
              child: ExcludeSemantics(
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Flexible(child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (note != null) Padding(padding: const EdgeInsetsDirectional.only(start: 6, top: 2), child: Text(note, style: ed.t.index.copyWith(color: ed.c.ink))),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
