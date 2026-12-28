import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/mock/mock_curation.dart';
import '../../../data/models/listing.dart';
import '../../../data/remote/api_exception.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../features/discovery/picks_controller.dart';
import '../../../features/home/presentation/controllers/home_controller.dart';
import '../../../features/home/presentation/widgets/why_sheet.dart';
import '../../../features/listings/logic/listing_cubit.dart';
import '../../../features/notifications/presentation/controllers/notifications_controller.dart';
import '../../../features/onboarding/presentation/controllers/session_controller.dart';
import '../../../features/search/presentation/controllers/listing_search_controller.dart';
import '../../../features/search/presentation/widgets/filters_sheet.dart';
import '../../../features/sell/presentation/controllers/sell_controller.dart';
import '../../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_products.dart';
import '../../widgets/ed_text.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/showcase_listings.dart';
import '../../../app/live_sync.dart';
import '../../../app/app_mode.dart';
import '../../../data/models/search_filters.dart';
import '../../../data/repositories/user_repository.dart';

/// Editorial home: oversized headline with photographs laid over it, an
/// integrated search, a category shelf, then curated sections numbered like
/// a magazine (featured, just listed from the backend, picked for you,
/// promo, recently viewed, budget, near you, winter collection).
///
/// Same data and actions as the original home (HomeController,
/// ListingCubit, ListingRepository, SellController, search controller).
class EdHomeScreen extends StatefulWidget {
  const EdHomeScreen({super.key});

  @override
  State<EdHomeScreen> createState() => _EdHomeScreenState();
}

class _EdHomeScreenState extends State<EdHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<HomeController>().ensureLoaded();
      final listings = context.read<ListingCubit>();
      if (listings.state is ListingInitial) listings.load();
    });
  }

  Future<void> _refresh() async {
    final listings = context.read<ListingCubit>();
    await Future.wait([context.read<HomeController>().refresh(), listings.load(), ?context.read<LiveSync?>()?.refresh()]);
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.select<HomeController, bool>((h) => h.loading);
    return EdScaffold(
      hasNav: true,
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        const SliverToBoxAdapter(child: _TopRow()),
        if (loading) const SliverToBoxAdapter(child: _Skeleton()) else const SliverToBoxAdapter(child: _Feed()),
      ],
    );
  }
}

void _open(BuildContext context, Listing l) => context.push(Routes.product(l.id));

void _browse(BuildContext context, String? categoryId) {
  context.read<ListingSearchController>().browseCategory(categoryId);
  context.push(Routes.results);
}

/// SEARCH · wilaya · ALERTS 03: the minimal top navigation.
class _TopRow extends StatelessWidget {
  const _TopRow();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final session = context.watch<SessionController>();
    final wilaya = context.read<ReferenceRepository>().wilaya(session.wilayaId);
    final unread = context.select<NotificationsController, int>((n) => n.unreadCount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xs, EdSpace.gutter, 0),
      child: Row(children: [
        EdLabelButton(label: s.search, onTap: () => context.push(Routes.search)),
        Expanded(
          child: Center(
            child: EdLabelButton(
              label: context.loc(wilaya.name),
              icon: AppIcons.pin,
              trailingIcon: AppIcons.chevronDown,
              semanticLabel: '${s.changeWilaya}: ${context.loc(wilaya.name)}',
              onTap: () async {
                final id = await showWilayaSheet(context, selectedId: session.wilayaId);
                if (id != null && context.mounted) context.read<SessionController>().setWilaya(id);
              },
            ),
          ),
        ),
        EdLabelButton(
          label: '${s.edAlerts} ${edIndex(unread)}',
          semanticLabel: '${s.notifications}, $unread',
          color: unread > 0 ? ed.c.ink : ed.c.ink3,
          onTap: () => context.push(Routes.notifications),
        ),
      ]),
    );
  }
}

class _Feed extends StatelessWidget {
  const _Feed();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final listings = context.watch<ListingRepository>();
    final home = context.watch<HomeController>();
    if (context.isLive) return _LiveFeed(listings: listings, recent: listings.byIds(home.recentlyViewed));
    final heroes = listings.byIds(MockCuration.featured);
    final picked = listings.byIds(MockCuration.pickedForYou);
    final recent = listings.byIds(home.recentlyViewed);
    final budget = listings.underBudget().take(6).toList();
    final near = listings.nearby(6).take(3).toList();
    var n = 0;
    String next() => edIndex(++n, 3);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EdEntrance(child: _Hero(photos: heroes)),
      const EdEntrance(delay: 2, child: _SearchBar()),
      const EdEntrance(delay: 2, child: _AllCategoriesButton()),
      const EdEntrance(delay: 3, child: _CategoryShelf()),
      EdIndexHeader(index: next(), title: s.featuredThisWeek, onTap: () => context.push(Routes.collection('winter'))),
      _Featured(listings: heroes),
      const _DraftStrip(),
      EdIndexHeader(index: next(), title: s.justListed),
      const _JustListed(),
      EdIndexHeader(index: next(), title: s.pickedForYou, onTap: () => context.push(Routes.picked)),
      EdMosaic(listings: picked, showFavourite: true, onOpen: (l) => _open(context, l)),
      const _Promo(),
      if (recent.isNotEmpty) ...[
        EdIndexHeader(
          index: next(),
          title: s.recentlyViewed,
          actionLabel: s.clear,
          onTap: () {
            context.read<HomeController>().clearRecent();
            AppToast.show(context, s.recentCleared);
          },
        ),
        EdProductRail(listings: recent, tileWidth: 128, aspectRatio: 1, onOpen: (l) => _open(context, l)),
      ],
      EdIndexHeader(
        index: next(),
        title: '${s.under} ${Formatters.amount(MockCuration.budgetLimit)} ${s.currency}',
        onTap: () => context.push(Routes.collection('budget')),
      ),
      EdProductRail(listings: budget, onOpen: (l) => _open(context, l)),
      EdIndexHeader(index: next(), title: s.newNearYou, actionLabel: s.map, onTap: () => context.push(Routes.collection('near'))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
        child: Column(children: [
          for (var i = 0; i < near.length; i++)
            EdLine(
              listing: near[i],
              meta: '${Formatters.catalogue(near[i].catalogueNo)} · ${near[i].distanceKm} ${s.km}',
              divider: i < near.length - 1,
              onTap: () => _open(context, near[i]),
            ),
        ]),
      ),
      const _WinterCollection(),
      const _CategoriesFooter(),
    ]);
  }
}

/// The home of the live app: the same layout, filled only with what the
/// backend has. A section without items is left out.
class _LiveFeed extends StatelessWidget {
  const _LiveFeed({required this.listings, required this.recent});
  final ListingRepository listings;
  final List<Listing> recent;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final session = context.watch<SessionController>();
    final wilaya = context.loc(context.read<ReferenceRepository>().wilaya(session.wilayaId).name);
    final newest = listings.search(const SearchFilters(sort: SortOrder.newest)).where((l) => l.isActive && l.imageUrls.isNotEmpty).take(3).toList();
    final saved = listings.mostSaved();
    final picks = context.watch<PicksController>();
    // Before the first answer, and with a backend that cannot recommend: what
    // fits the interests chosen at the start.
    final reasons = {for (final p in picks.items.take(4)) p.listing.id: p.reason};
    final picked = picks.items.isNotEmpty
        ? [for (final p in picks.items.take(4)) p.listing]
        : listings.matching(categories: session.categories, from: session.budget.start, to: session.budget.end);
    final budget = listings.underBudget().where((l) => l.sellerId != UserRepository.meId).take(6).toList();
    final near = listings.inWilaya(session.wilayaId);
    var n = 0;
    String next() => edIndex(++n, 3);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EdEntrance(child: _Hero(photos: newest, kicker: s.onSaleIn(near.length, wilaya))),
      const EdEntrance(delay: 2, child: _SearchBar()),
      const EdEntrance(delay: 2, child: _AllCategoriesButton()),
      const _DraftStrip(),
      EdIndexHeader(index: next(), title: s.justListed),
      const _JustListed(),
      const EdEntrance(delay: 3, child: _CategoryShelf()),
      if (saved.isNotEmpty) ...[EdIndexHeader(index: next(), title: s.mostSaved), _Featured(listings: saved)],
      if (picked.isNotEmpty) ...[
        EdIndexHeader(
          index: next(),
          title: s.pickedForYou,
          actionLabel: picks.supported ? null : s.whyThese,
          onTap: () => picks.supported ? context.push(Routes.picked) : showWhySheet(context),
        ),
        EdMosaic(listings: picked, showFavourite: true, captionOf: (l) => switch (reasons[l.id]) { final r? => s.pickReason(r), null => null }, onOpen: (l) => _open(context, l)),
      ],
      const _Promo(),
      if (recent.isNotEmpty) ...[
        EdIndexHeader(
          index: next(),
          title: s.recentlyViewed,
          actionLabel: s.clear,
          onTap: () {
            context.read<HomeController>().clearRecent();
            AppToast.show(context, s.recentCleared);
          },
        ),
        EdProductRail(listings: recent, tileWidth: 128, aspectRatio: 1, onOpen: (l) => _open(context, l)),
      ],
      if (budget.isNotEmpty) ...[
        EdIndexHeader(
          index: next(),
          title: '${s.under} ${Formatters.amount(MockCuration.budgetLimit)} ${s.currency}',
          onTap: () => context.push(Routes.collection('budget')),
        ),
        EdProductRail(listings: budget, onOpen: (l) => _open(context, l)),
      ],
      if (near.isNotEmpty) ...[
        EdIndexHeader(index: next(), title: s.inYourWilaya(wilaya), onTap: () => context.push(Routes.collection('near'))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
          child: Column(children: [
            for (final l in near.take(3)) EdLine(listing: l, divider: l != near.take(3).last, onTap: () => _open(context, l)),
          ]),
        ),
      ],
      const _CategoriesFooter(),
    ]);
  }
}

/// Oversized headline with two photographs laid over the words.
class _Hero extends StatelessWidget {
  const _Hero({required this.photos, this.kicker});
  final List<Listing> photos;
  final String? kicker;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final session = context.watch<SessionController>();
    final wilaya = context.read<ReferenceRepository>().wilaya(session.wilayaId);
    final a = photos.isNotEmpty ? photos.first : null;
    final b = photos.length > 2 ? photos[2] : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        EdLabel(kicker ?? s.edObjectsIn(Formatters.amount(MockCuration.totalObjects), context.loc(wilaya.name)), color: ed.c.ink3),
        const SizedBox(height: EdSpace.md),
        LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          return Stack(clipBehavior: Clip.none, children: [
            Padding(
              padding: EdgeInsetsDirectional.only(end: w * .08),
              child: EdMegaLines(s.edHomeMega, style: ed.t.mega),
            ),
            if (a != null)
              PositionedDirectional(
                top: -6,
                end: 0,
                width: w * .3,
                child: _FloatingPhoto(listing: a, aspectRatio: .82),
              ),
            if (b != null)
              PositionedDirectional(
                bottom: -18,
                end: w * .2,
                width: w * .22,
                child: _FloatingPhoto(listing: b, aspectRatio: 1),
              ),
          ]);
        }),
        const SizedBox(height: EdSpace.xl),
      ]),
    );
  }
}

class _FloatingPhoto extends StatelessWidget {
  const _FloatingPhoto({required this.listing, required this.aspectRatio});
  final Listing listing;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: () => _open(context, listing),
        scale: .96,
        semanticLabel: context.loc(listing.title),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(EdRadius.image),
            boxShadow: const [BoxShadow(color: Color(0x290D0D0D), blurRadius: 26, offset: Offset(0, 12))],
          ),
          child: EdPhoto(listing: listing, aspectRatio: aspectRatio, radius: EdRadius.image, showStatus: false),
        ),
      );
}

/// Search integrated into the page: a wide pill and a filters disc.
class _SearchBar extends StatelessWidget {
  const _SearchBar();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, 0),
      child: Row(children: [
        Expanded(
          child: Pressable(
            onTap: () => context.push(Routes.search),
            scale: .98,
            semanticLabel: context.isLive ? s.searchHint : s.searchObjects(Formatters.amount(MockCuration.totalObjects)),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(color: ed.c.surface, borderRadius: BorderRadius.circular(EdRadius.pill), border: Border.all(color: ed.c.line)),
              child: ExcludeSemantics(
                child: Row(children: [
                  AppIcon(AppIcons.search, size: 18, color: ed.c.ink),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(context.isLive ? s.searchHint : s.searchObjects(Formatters.amount(MockCuration.totalObjects)), style: ed.t.small.copyWith(color: ed.c.ink3, fontSize: 14), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        EdCircleButton(
          icon: AppIcons.filter,
          style: EdCircleStyle.inverse,
          size: 52,
          semanticLabel: s.filters,
          onPressed: () async {
            final applied = await showFiltersSheet(context);
            if (applied && context.mounted) context.push(Routes.results);
          },
        ),
      ]),
    );
  }
}

/// Opens the categories index without scrolling down to the footer.
class _AllCategoriesButton extends StatelessWidget {
  const _AllCategoriesButton();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter, 0),
        child: EdButton(
          label: context.strings.edAllCategories,
          icon: AppIcons.grid,
          trailingIcon: AppIcons.forward,
          style: EdButtonStyle.outline,
          height: 48,
          expand: true,
          onPressed: () => context.push(Routes.categories),
        ),
      );
}

/// Horizontal category words (selected one large and dark, the others
/// faded) above a shelf of that category's items.
class _CategoryShelf extends StatefulWidget {
  const _CategoryShelf();

  @override
  State<_CategoryShelf> createState() => _CategoryShelfState();
}

class _CategoryShelfState extends State<_CategoryShelf> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final cats = context.read<ReferenceRepository>().categories;
    final cat = cats[_selected];
    final labels = [for (final c in cats) context.loc(c.label)];
    final items = context.watch<ListingRepository>().all.where((l) => l.categoryId == cat.id && !l.isSold).take(8).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: EdSpace.section),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
        child: Row(children: [
          Expanded(child: EdLabel(s.edBrowse, color: ed.c.ink3)),
          EdLabelButton(label: s.seeAll, trailingIcon: AppIcons.forward, semanticLabel: '${s.seeAll}: ${context.loc(cat.label)}', onTap: () => _browse(context, cat.id)),
        ]),
      ),
      SizedBox(
        height: 54,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter - 4),
          itemCount: cats.length,
          itemBuilder: (_, i) {
            final on = i == _selected;
            return Pressable(
              onTap: () => setState(() => _selected = i),
              selected: on,
              scale: .96,
              semanticLabel: labels[i],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  child: AnimatedDefaultTextStyle(
                    duration: EdMotion.of(context, EdMotion.medium),
                    curve: EdMotion.ease,
                    style: ed.t.headline.copyWith(fontSize: on ? 32 : 22, color: on ? ed.c.ink : ed.c.ghost),
                    child: ExcludeSemantics(child: Text(labels[i])),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: EdSpace.md),
      AnimatedSwitcher(
        duration: EdMotion.of(context, EdMotion.medium),
        switchInCurve: EdMotion.ease,
        // Only the new row: the one before may have the same key when the
        // listings change twice in a moment.
        layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
        child: items.isEmpty
            ? Padding(
                key: ValueKey('empty-${cat.id}'),
                padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter, vertical: EdSpace.xl),
                child: Text(s.edNothingYet, style: ed.t.small),
              )
            : KeyedSubtree(
                key: ValueKey(cat.id),
                child: EdProductRail(listings: items, tileWidth: 118, aspectRatio: .86, onOpen: (l) => _open(context, l)),
              ),
      ),
    ]);
  }
}

/// One tall photograph and two smaller ones, offset: the featured spread.
class _Featured extends StatelessWidget {
  const _Featured({required this.listings});
  final List<Listing> listings;

  @override
  Widget build(BuildContext context) {
    if (listings.length < 3) return EdMosaic(listings: listings, onOpen: (l) => _open(context, l));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 11, child: EdProductTile(listing: listings[0], aspectRatio: .7, radius: EdRadius.imageLarge, showFavourite: true, onTap: () => _open(context, listings[0]))),
          const SizedBox(width: 12),
          Expanded(
            flex: 8,
            child: Column(children: [
              const SizedBox(height: 56),
              EdProductTile(listing: listings[1], aspectRatio: .9, onTap: () => _open(context, listings[1])),
              const SizedBox(height: 18),
              EdProductTile(listing: listings[2], aspectRatio: 1.1, onTap: () => _open(context, listings[2])),
            ]),
          ),
        ]),
        if (listings.length > 3) ...[
          const SizedBox(height: 18),
          FractionallySizedBox(
            widthFactor: .62,
            alignment: AlignmentDirectional.centerEnd,
            child: EdProductTile(listing: listings[3], aspectRatio: 1.3, onTap: () => _open(context, listings[3])),
          ),
        ],
      ]),
    );
  }
}

/// "Finish your listing": the draft whose upload failed.
class _DraftStrip extends StatelessWidget {
  const _DraftStrip();

  @override
  Widget build(BuildContext context) {
    final sell = context.watch<SellController>();
    final failed = sell.savedDrafts.where((d) => d.uploadFailed).toList();
    if (failed.isEmpty) return const SizedBox.shrink();
    final d = failed.first;
    final s = context.strings;
    final ed = context.ed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xl, EdSpace.gutter, 0),
      child: Pressable(
        semanticLabel: '${s.finishListing}, ${context.loc(d.title)}',
        onTap: () {
          context.read<SellController>().showFailedUpload(d, context.stringsNow.of(d.title));
          context.push(Routes.sellUpload);
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
          decoration: BoxDecoration(color: ed.c.inverse, borderRadius: BorderRadius.circular(EdRadius.image)),
          child: ExcludeSemantics(
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  EdLabel(s.finishListing, color: EdPalette.lilac),
                  const SizedBox(height: 6),
                  ContentText(context.loc(d.title), style: ed.t.title.copyWith(color: ed.c.onInverse), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(s.photosUploaded(SellController.failedUploadDone, SellController.failedUploadProgress.length), style: ed.t.small.copyWith(color: ed.c.onInverse.withValues(alpha: .6))),
                ]),
              ),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: ed.c.onInverse, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: AppIcon(AppIcons.refresh, size: 18, color: ed.c.inverse),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The newest listings stored on the backend (ListingCubit), as a list of
/// names in large type. Loading, error with retry and empty states kept.
class _JustListed extends StatelessWidget {
  const _JustListed();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    return BlocBuilder<ListingCubit, ListingState>(
      builder: (context, state) {
        final items = state.listings.take(5).toList();
        return switch (state) {
          ListingFailure(:final kind) when items.isEmpty => Padding(
              padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.listingsUnavailable, style: ed.t.title),
                const SizedBox(height: 6),
                Text(switch (kind) {
                  ApiErrorKind.network || ApiErrorKind.timeout => s.listingsUnavailableNetwork,
                  _ => s.listingsUnavailableServer,
                }, style: ed.t.small),
                const SizedBox(height: EdSpace.md),
                EdButton(label: s.tryAgain, style: EdButtonStyle.outline, height: 44, onPressed: () => context.read<ListingCubit>().load()),
              ]),
            ),
          ListingInitial() || ListingLoading() when items.isEmpty => Semantics(
              label: s.justListedLoading,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final w in const [.8, .55, .7])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: FractionallySizedBox(
                        widthFactor: w,
                        child: Container(height: 22, decoration: BoxDecoration(color: ed.c.surface2, borderRadius: BorderRadius.circular(6))),
                      ),
                    ),
                ]),
              ),
            ),
          ListingLoaded() when items.isEmpty => Padding(
              padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
              child: Text(s.justListedEmpty, style: ed.t.small),
            ),
          _ => EdTypeList(listings: items, onOpen: (l) => _open(context, l)),
        };
      },
    );
  }
}

/// A pastel colour composition: oversized words, a photograph, one action.
class _Promo extends StatelessWidget {
  const _Promo();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final photo = showcaseListings(const ['l21']).firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xl, EdSpace.gutter, 0),
      child: Pressable(
        onTap: () => context.go(Routes.sell),
        scale: .985,
        semanticLabel: s.promoTitle,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: ed.c.isDark ? EdPalette.lilac.withValues(alpha: .9) : EdPalette.lilac, borderRadius: BorderRadius.circular(EdRadius.block)),
          child: ExcludeSemantics(
            child: Stack(children: [
              if (photo != null)
                PositionedDirectional(
                  end: -18,
                  bottom: -24,
                  width: 150,
                  child: Transform.rotate(angle: .08, child: EdPhoto(listing: photo, aspectRatio: .8, radius: EdRadius.image, showStatus: false)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  EdLabel(s.newListing, color: EdPalette.ink.withValues(alpha: .55)),
                  const SizedBox(height: 14),
                  FractionallySizedBox(
                    widthFactor: .78,
                    child: EdMegaLines(s.edPromoMega, style: ed.t.display.copyWith(color: EdPalette.ink), accentColor: EdPalette.ink.withValues(alpha: .5)),
                  ),
                  const SizedBox(height: 12),
                  FractionallySizedBox(widthFactor: .6, child: Text(s.promoBody, style: ed.t.small.copyWith(color: EdPalette.ink.withValues(alpha: .7)))),
                  const SizedBox(height: 18),
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(color: EdPalette.ink, borderRadius: BorderRadius.circular(EdRadius.pill)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(ed.upper(s.edSellCta), style: ed.t.button.copyWith(color: EdPalette.white)),
                      const SizedBox(width: 8),
                      const AppIcon(AppIcons.arrowUpRight, size: 16, color: EdPalette.white),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The winter coats collection as a fanned stack of photographs.
class _WinterCollection extends StatelessWidget {
  const _WinterCollection();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final items = context.read<ListingRepository>().byIds(MockCuration.winterCoats);
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.section, EdSpace.gutter, 0),
      child: Pressable(
        onTap: () => context.push(Routes.collection('winter')),
        scale: .985,
        semanticLabel: s.coatsWorth,
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            EdFan(listings: items, height: 170),
            const SizedBox(height: EdSpace.xl),
            EdLabel('${s.editedByIterra} · ${MockCuration.winterCoats.length} ${s.objects}', color: ed.c.ink3),
            const SizedBox(height: 8),
            Text(s.coatsWorth, style: ed.t.headline),
          ]),
        ),
      ),
    );
  }
}

/// "4 100 objects near you (9)": the closing typographic block, leading to
/// the categories index.
class _CategoriesFooter extends StatelessWidget {
  const _CategoriesFooter();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final ref = context.read<ReferenceRepository>();
    final repo = context.watch<ListingRepository>();
    final live = context.isLive;
    int count(String id) => live ? repo.all.where((l) => l.isActive && l.categoryId == id).length : ref.category(id).count;
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.section + 8, EdSpace.gutter, 0),
      child: Pressable(
        onTap: () => context.push(Routes.categories),
        scale: .985,
        semanticLabel: s.edAllCategories,
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final id in MockCuration.trendingCategories)
              Text('${context.loc(ref.category(id).label)}: ${Formatters.amount(count(id))}', style: ed.t.index.copyWith(fontSize: 11)),
            const SizedBox(height: EdSpace.md),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: EdMegaLines(live ? '${Formatters.amount(repo.onSale)}\n${s.edObjectsLive}' : '${Formatters.amount(MockCuration.totalObjects)}\n${s.edObjectsWord}', style: ed.t.display.copyWith(fontSize: 52)),
              ),
              Text('(${ref.categories.length})', style: ed.t.display.copyWith(fontWeight: FontWeight.w300, color: ed.c.ink3, fontSize: 40)),
            ]),
            const SizedBox(height: EdSpace.md),
            Row(children: [
              Text(ed.upper(s.edAllCategories), style: ed.t.label),
              const SizedBox(width: 6),
              AppIcon(AppIcons.forward, size: 14, color: ed.c.ink),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final c = context.ed.c;
    Widget block(double h, {double? w, double r = EdRadius.image}) =>
        Container(height: h, width: w, decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(r)));
    return Semantics(
      label: context.strings.loadingLabel,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xl, EdSpace.gutter, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          block(62, w: 220, r: 10),
          const SizedBox(height: 10),
          block(62, w: 280, r: 10),
          const SizedBox(height: 10),
          block(62, w: 180, r: 10),
          const SizedBox(height: EdSpace.xl),
          block(52, r: EdRadius.pill),
          const SizedBox(height: EdSpace.xl),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 11, child: block(240)),
            const SizedBox(width: 12),
            Expanded(flex: 8, child: Column(children: [const SizedBox(height: 56), block(150)])),
          ]),
        ]),
      ),
    );
  }
}
