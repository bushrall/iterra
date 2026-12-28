import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/recommendation.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_grid.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_text.dart';

/// All the items comparable to one: the closest apart from the broader
/// alternatives, optionally in the same size only.
class EdSimilarScreen extends StatefulWidget {
  const EdSimilarScreen({super.key, required this.listingId});
  final String listingId;

  @override
  State<EdSimilarScreen> createState() => _EdSimilarScreenState();
}

class _EdSimilarScreenState extends State<EdSimilarScreen> {
  static const _page = 20;

  List<SimilarItem> _items = const [];
  int _total = 0;
  bool _hasSize = false;
  bool _sameSize = false;
  bool _loading = true;
  bool _more = false;
  ApiException? _error;
  int _run = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool next = false}) async {
    if (!mounted || next && _more) return;
    final run = next ? _run : ++_run;
    final repo = context.read<ListingRepository>();
    setState(() {
      next ? _more = true : _loading = true;
      _error = null;
    });
    try {
      if (repo.maybeById(widget.listingId) == null) await repo.load(widget.listingId);
      final offset = next ? _items.length : 0;
      final found = await repo.loadSimilar(widget.listingId, limit: _page, offset: offset, sameSize: _sameSize);
      if (!mounted || run != _run) return;
      final known = {if (next) for (final i in _items) i.listingId};
      _items = [if (next) ..._items, for (final i in found.items) if (!known.contains(i.listingId)) i];
      // An empty page ends it, whatever was counted before.
      _total = found.items.isEmpty ? _items.length : found.total;
      _hasSize = found.hasSize;
    } on ApiException catch (e) {
      if (!mounted || run != _run) return;
      _error = e;
    }
    setState(() => _loading = _more = false);
  }

  void _open(Listing l) => context.push(Routes.product(l.id));

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final repo = context.watch<ListingRepository>();
    final l = repo.maybeById(widget.listingId);
    if (l == null && !_loading) return NotFoundView(message: s.notAvailable);
    List<Listing> of(bool close) =>
        repo.byIds([for (final i in _items) if (i.tier.isClose == close) i.listingId]).where((l) => !l.isSold).toList();
    final (close, broader) = (of(true), of(false));
    final hasMore = _items.length < _total;
    Widget label(String text) => SliverToBoxAdapter(
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter), child: EdSectionLabel(text, top: 0)),
        );
    return EdScaffold(
      onRefresh: _load,
      slivers: [
        const SliverToBoxAdapter(child: EdTopBar(leading: EdBackButton())),
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, EdSpace.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: EdAccentText(s.similarItems, style: ed.t.display)),
              const SizedBox(height: EdSpace.sm),
              if (l != null) Text(s.similarTo(context.loc(l.title)), style: ed.t.body.copyWith(color: ed.c.ink3), maxLines: 2, overflow: TextOverflow.ellipsis),
              if (_hasSize) ...[
                const SizedBox(height: EdSpace.md),
                EdChip(
                  label: s.sameSizeOnly,
                  selected: _sameSize,
                  onTap: () {
                    _sameSize = !_sameSize;
                    _load();
                  },
                ),
              ],
            ]),
          ),
        ),
        if (_loading)
          const SliverToBoxAdapter(child: EdMosaicSkeleton())
        else if (_items.isEmpty && _error != null)
          SliverToBoxAdapter(
            child: EdEmptyState(title: s.couldNotLoad, body: s.apiError(_error!), actions: [EdButton(label: s.tryAgain, height: 46, onPressed: _load)]),
          )
        else if (close.isEmpty && broader.isEmpty && !hasMore)
          SliverToBoxAdapter(child: EdEmptyState(title: s.similarEmptyTitle, body: s.similarEmptyBody))
        else ...[
          if (close.isNotEmpty) ...[label(s.similarClose), EdMosaicSliver(listings: close, onOpen: _open)],
          if (broader.isNotEmpty) ...[label(s.similarBroader), EdMosaicSliver(listings: broader, onOpen: _open)],
          SliverList.list(children: [
            EdMoreFooter(
              key: ValueKey((_items.length, _error != null, hasMore)),
              onVisible: hasMore ? () => _load(next: true) : null,
              failed: _error != null && !_more,
            ),
          ]),
        ],
      ],
    );
  }
}
