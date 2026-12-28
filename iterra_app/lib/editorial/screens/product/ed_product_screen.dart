import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/listing_photos.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/variant.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/discovery/taste_log.dart';
import '../../../features/home/presentation/controllers/home_controller.dart';
import '../../../features/home/presentation/widgets/why_sheet.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/product/presentation/widgets/offer_sheet.dart';
import '../../../features/product/presentation/widgets/price_check_card.dart';
import '../../../features/product/presentation/widgets/report_sheet.dart';
import '../../../features/saved/presentation/controllers/favorites_controller.dart';
import '../../../features/search/presentation/controllers/listing_search_controller.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/star_rating.dart';
import '../../../shared/widgets/indicators/status_path.dart';
import '../../../shared/widgets/layout/map_placeholder.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_products.dart';
import '../../widgets/ed_similar.dart';
import '../../widgets/ed_stock.dart';
import '../../widgets/ed_text.dart';
import '../../widgets/ed_variants.dart';
import '../../../core/utils/share_link.dart';
import '../../../data/remote/api_exception.dart';
import '../../../app/app_mode.dart';

/// Product page as an editorial showcase: an edge-to-edge photograph pager
/// with a thumbnail strip, the name in large type, the price, actions as
/// big words, a specification table, then trust (seller, price check,
/// meeting area, status path). Same actions and rules as the original
/// product screen: offer, chat, favourite, share, report, reserved / sold /
/// own-listing states, recently viewed.
class EdProductScreen extends StatefulWidget {
  const EdProductScreen({super.key, required this.listingId});
  final String listingId;

  @override
  State<EdProductScreen> createState() => _EdProductScreenState();
}

class _EdProductScreenState extends State<EdProductScreen> with WidgetsBindingObserver {
  final _pages = PageController();
  int _page = 0;
  bool _loading = false;

  /// The size and color being looked at.
  late int? _variantId = context.read<ConversationsController>().chosenVariants[widget.listingId];

  ListingVariant? _variant(Listing l) => l.variants.where((v) => v.id == _variantId).firstOrNull;

  /// Time on this page while the app is on the screen.
  final _looking = Stopwatch()..start();
  late final TasteLog? _log = context.read<TasteLog?>();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => state == AppLifecycleState.resumed ? _looking.start() : _looking.stop();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _log?.opened(widget.listingId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<HomeController>().recordView(widget.listingId);
      if (context.isLive) _load();
    });
  }

  /// The price or the status may have changed since the list was loaded.
  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await context.read<ListingRepository>().load(widget.listingId);
    } on ApiException catch (e) {
      debugPrint('Iterra: item not refreshed ($e)');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _log?.stayed(widget.listingId, _looking.elapsed);
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    if (EdMotion.of(context, EdMotion.medium) == Duration.zero) {
      _pages.jumpToPage(i);
    } else {
      _pages.animateToPage(i, duration: EdMotion.medium, curve: EdMotion.ease);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final repo = context.watch<ListingRepository>();
    final l = repo.maybeById(widget.listingId);
    if (l == null) {
      return _loading
          ? Scaffold(backgroundColor: ed.c.ground, body: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)))
          : NotFoundView(message: s.notAvailable);
    }
    final live = context.isLive;
    final ref = context.read<ReferenceRepository>();
    final cat = ref.category(l.categoryId);
    final wilaya = ref.wilaya(l.wilayaId);
    final mine = l.sellerId == UserRepository.meId;
    final r = l.priceRange;
    final fair = r.isFair(l.price);
    final fairLabel = !fair ? s.aboveTypical : r.isBelow(l.price) ? s.belowTypical : s.fairPrice;
    final stage = l.isSold ? 3 : l.isReserved ? 1 : 0;
    final photoCount = ListingPhotos.pageCount(l);
    final title = context.loc(l.title);
    // Distances, districts and typical prices are only known in the demo.
    final place = context.loc(wilaya.name);
    final where = live ? place : mine ? '${s.myDistrict}, $place' : '$place · ${l.distanceKm} ${s.km}';
    final height = MediaQuery.sizeOf(context).height;
    final top = MediaQuery.paddingOf(context).top;
    final photoHeight = (height * .6).clamp(380.0, 620.0);

    return EdScaffold(
      topSafeArea: false,
      // The photo runs under the status bar; the band appears once the
      // text below it scrolls up there.
      statusBarScrimAfter: photoHeight - top,
      bottomBar: _ActionBar(listing: l, mine: mine),
      slivers: [
        // ── photographs ──
        SliverToBoxAdapter(
          child: Stack(children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(EdRadius.block)),
              child: SizedBox(
                height: photoHeight,
                child: ColoredBox(
                  color: ed.c.photoBackdrop,
                  child: PageView.builder(
                    controller: _pages,
                    itemCount: photoCount,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => context.push(Routes.gallery(l.id, i)),
                      child: EdPhoto(listing: l, index: i, radius: 0, showStatus: false, semanticLabel: '$title, ${s.photoOf(i + 1, photoCount)}'),
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: top + 8,
              start: 14,
              end: 14,
              child: Row(children: [
                const EdBackButton(style: EdCircleStyle.glass),
                const Spacer(),
                EdCircleButton(
                  icon: AppIcons.share,
                  style: EdCircleStyle.glass,
                  semanticLabel: s.share,
                  onPressed: () => ShareLinks.shareListing(context, l.id),
                ),
                EdHeart(listingId: l.id, size: 44),
              ]),
            ),
            PositionedDirectional(
              bottom: 16,
              start: 18,
              child: Semantics(
                button: true,
                label: s.openGallery,
                child: GestureDetector(
                  onTap: () => context.push(Routes.gallery(l.id, _page)),
                  child: EdOverlayTag(text: '${_page + 1} / $photoCount', dark: true),
                ),
              ),
            ),
            if (!l.isActive)
              PositionedDirectional(bottom: 16, end: 18, child: EdOverlayTag(text: edUnavailable(s, l))),
          ]),
        ),
        // ── thumbnails ──
        if (photoCount > 1)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
              child: Row(children: [
                for (var i = 0; i < photoCount; i++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Pressable(
                      onTap: () => _goTo(i),
                      selected: i == _page,
                      semanticLabel: s.photoOf(i + 1, photoCount),
                      child: AnimatedOpacity(
                        duration: EdMotion.of(context, EdMotion.fast),
                        opacity: i == _page ? 1 : .45,
                        child: SizedBox(width: 52, height: 62, child: EdPhoto(listing: l, index: i, radius: 12, showStatus: false)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        // ── name, price ──
        SliverToBoxAdapter(
          child: EdEntrance(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xl, EdSpace.gutter, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                EdLabel('${context.loc(cat.label)} · ${Formatters.catalogue(l.catalogueNo)}', color: ed.c.ink3),
                const SizedBox(height: EdSpace.md),
                Semantics(header: true, child: ContentText(title, style: ed.t.display.copyWith(fontSize: 40))),
                const SizedBox(height: EdSpace.sm),
                ContentText(context.loc(l.subtitle), style: ed.t.lead.copyWith(color: ed.c.ink2)),
                const SizedBox(height: EdSpace.xl),
                Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, runSpacing: 8, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: Formatters.amount(l.price), style: ed.t.priceLarge),
                    TextSpan(text: l.isMultiple ? ' ${s.currency} ${s.perUnit}' : ' ${s.currency}', style: ed.t.label.copyWith(color: ed.c.ink3)),
                  ])),
                  if (l.wasPrice != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(Formatters.amount(l.wasPrice!), style: ed.t.price.copyWith(color: ed.c.ink3, decoration: TextDecoration.lineThrough, decorationColor: ed.c.ink3)),
                    ),
                  if (!live) Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: fair ? EdPalette.powder : EdPalette.blush, borderRadius: BorderRadius.circular(EdRadius.pill)),
                      child: Text(ed.upper(fairLabel), style: ed.t.label.copyWith(color: EdPalette.ink, fontSize: 9.5)),
                    ),
                  ),
                ]),
                if (l.stock case final stock?) ...[
                  const SizedBox(height: EdSpace.md),
                  Align(alignment: AlignmentDirectional.centerStart, child: EdAvailability(stock: _variant(l)?.stock ?? stock)),
                ],
                if (l.hasVariants && !l.isSold) ...[
                  const SizedBox(height: EdSpace.lg),
                  EdVariantPicker(
                    listing: l,
                    initial: _variantId,
                    onChanged: (v) {
                      final chosen = context.read<ConversationsController>().chosenVariants;
                      v == null ? chosen.remove(l.id) : chosen[l.id] = v.id;
                      setState(() => _variantId = v?.id);
                    },
                  ),
                ],
              ]),
            ),
          ),
        ),
        // ── actions as words ──
        SliverToBoxAdapter(child: _WordActions(listing: l, mine: mine)),
        // ── specification table ──
        SliverToBoxAdapter(
          child: EdIndexHeader(index: '01', title: s.aboutItem),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ContentText(context.loc(l.description), style: ed.t.lead.copyWith(height: 1.45)),
              const SizedBox(height: EdSpace.xl),
              _SpecTable(rows: [
                (s.condition, context.loc(l.condition.label)),
                for (final a in l.attributes) (context.loc(a.label), context.loc(a.value)),
                (s.area, where),
                (s.listed, s.daysAgo(l.postedDaysAgo)),
                if (live && l.savedCount > 0) (s.navSaved, '${l.savedCount}'),
              ]),
              if (l.reason != null) ...[
                const SizedBox(height: EdSpace.lg),
                Pressable(
                  onTap: () => showWhySheet(context),
                  semanticLabel: '${s.whySeeing}: ${context.loc(l.reason!.label)}',
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: ed.c.isDark ? EdPalette.lilac.withValues(alpha: .16) : EdPalette.lilac.withValues(alpha: .45), borderRadius: BorderRadius.circular(EdRadius.image)),
                    child: ExcludeSemantics(
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            EdLabel(s.whySeeing, color: ed.c.ink2),
                            const SizedBox(height: 6),
                            Text(context.loc(l.reason!.label), style: ed.t.title),
                          ]),
                        ),
                        AppIcon(AppIcons.spark, size: 20, color: ed.c.ink),
                      ]),
                    ),
                  ),
                ),
              ],
            ]),
          ),
        ),
        // ── seller ──
        SliverToBoxAdapter(child: EdIndexHeader(index: '02', title: s.seller)),
        SliverToBoxAdapter(child: _Seller(sellerId: l.sellerId)),
        // ── price check ──
        if (!live) SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, 0),
            child: PriceCheckCard(listing: l),
          ),
        ),
        // ── where to meet ──
        SliverToBoxAdapter(child: EdIndexHeader(index: '03', title: s.whereToMeet)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!live) ...[
                ClipRRect(borderRadius: BorderRadius.circular(EdRadius.image), child: const MapPlaceholder()),
                const SizedBox(height: EdSpace.md),
              ],
              Row(children: [
                Expanded(child: Text(where, style: ed.t.lead)),
                Flexible(child: Text(s.exactSpotAfter, style: ed.t.small.copyWith(color: ed.c.ink3), textAlign: TextAlign.end)),
              ]),
            ]),
          ),
        ),
        // ── status path ──
        SliverToBoxAdapter(child: EdIndexHeader(index: '04', title: s.howItStands)),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter), child: StatusPath(stage: stage))),
        // ── similar ──
        SliverToBoxAdapter(child: EdSimilarSection(listing: l, index: '05')),
        if (!mine)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter - 4, EdSpace.xl, EdSpace.gutter, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: EdLabelButton(label: s.reportListing, icon: AppIcons.flag, color: ed.c.ink3, onTap: () => showReportSheet(context, listingId: l.id)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Actions in large type, as in the reference's "↑ Publish / ✂ Edit /
/// + Add style": save, share, see the seller's other items.
class _WordActions extends StatelessWidget {
  const _WordActions({required this.listing, required this.mine});
  final Listing listing;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final saved = context.select<FavoritesController, bool>((f) => f.isFavourite(listing.id));
    final seller = context.watch<UserRepository>().byId(listing.sellerId);
    Widget word(AppIcons icon, String label, VoidCallback onTap) => Pressable(
          onTap: onTap,
          scale: .98,
          semanticLabel: label,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ExcludeSemantics(
              child: Row(children: [
                AppIcon(icon, size: 26, color: ed.c.ink, strokeWidth: 1.5),
                const SizedBox(width: 12),
                Flexible(child: Text(label, style: ed.t.headline.copyWith(fontSize: 32), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xxl, EdSpace.gutter, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!mine || !context.isLive) word(saved ? AppIcons.heartFilled : AppIcons.plus, saved ? s.edSavedWord : s.favouriteLabel, () {
          final now = context.read<FavoritesController>().toggle(listing.id);
          AppToast.show(context, now ? s.savedToast : s.removedFromSaved, icon: AppIcons.heartFilled);
        }),
        word(AppIcons.share, s.share, () => ShareLinks.shareListing(context, listing.id)),
        if (mine && context.isLive && listing.isActive) word(AppIcons.edit, s.editListing, () => context.push(Routes.editListing(listing.id))),
        if (mine && listing.stock != null && !listing.isSold) word(AppIcons.box, s.stock, () => context.push(Routes.stock(listing.id))),
        if (!mine && seller.name.isNotEmpty) word(AppIcons.arrow, seller.firstName, () => context.push(Routes.seller(seller.id))),
      ]),
    );
  }
}

/// Label / value table (the "02 DESIGNER · 032c" column layout).
class _SpecTable extends StatelessWidget {
  const _SpecTable({required this.rows});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Column(children: [
      for (var i = 0; i < rows.length; i++)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 120,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(edIndex(i), style: ed.t.index),
                Text(ed.upper(rows[i].$1), style: ed.t.label.copyWith(fontSize: 10, color: ed.c.ink2)),
              ]),
            ),
            Expanded(child: Text(rows[i].$2, style: ed.t.lead.copyWith(fontSize: 16))),
          ]),
        ),
    ]);
  }
}

class _Seller extends StatelessWidget {
  const _Seller({required this.sellerId});
  final String sellerId;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final u = context.watch<UserRepository>().byId(sellerId);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
      child: Pressable(
        onTap: () => context.push(Routes.seller(u.id)),
        scale: .98,
        semanticLabel: '${u.name}, ${u.ratingText}, ${s.handoversOf(u.handovers)}',
        child: ExcludeSemantics(
          child: Row(children: [
            Avatar(asset: u.avatar, name: u.name, size: 64),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(BidiText.isolateIn(context, u.name), style: ed.t.title.copyWith(fontSize: 22), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
                  StarRating(rating: u.rating),
                  Text([if (u.reviewCount > 0) u.ratingText else s.noReviewsYet, s.handoversOf(u.handovers), if (u.responseTime.isNotEmpty) '${s.replies} ${u.responseTime}'].join(' · '), style: ed.t.small.copyWith(color: ed.c.ink3)),
                ]),
              ]),
            ),
            AppIcon(AppIcons.forward, size: 18, color: ed.c.ink),
          ]),
        ),
      ),
    );
  }
}

/// Bottom bar: the same states as the original (own listing, sold,
/// reserved, open to offers) as a square solid block plus a text action.
class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.listing, required this.mine});
  final Listing listing;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final l = listing;
    if (mine && l.isSold && l.stock != null) {
      return EdBottomBar(children: [
        Expanded(child: EdButton(label: s.addStock, icon: AppIcons.plus, square: true, expand: true, onPressed: () => context.push(Routes.stock(l.id)))),
      ]);
    }
    if (mine) {
      return EdBottomBar(children: [
        Expanded(child: EdButton(label: s.viewInMe, icon: AppIcons.user, square: true, expand: true, onPressed: () => context.go(Routes.me))),
      ]);
    }
    if (l.isSold) {
      return EdBottomBar(children: [
        Expanded(
          child: EdButton(
            label: s.seeSimilar,
            square: true,
            expand: true,
            onPressed: () {
              context.read<ListingSearchController>().browseCategory(l.categoryId);
              context.push(Routes.results);
            },
          ),
        ),
      ]);
    }
    final holdEnd = l.isReserved ? context.read<ConversationsController>().holdEndFor(l.id) : null;
    void openChat() {
      final id = context.read<ConversationsController>().openThreadFor(l);
      context.push(Routes.conversation(id));
    }

    return EdBottomBar(children: [
      if (l.isReserved)
        Expanded(child: EdButton(label: holdEnd == null ? s.statusReserved : s.reservedUntil(s.weekdayName(holdEnd.weekday)), icon: AppIcons.lock, square: true, expand: true, onPressed: null))
      else if (l.openToOffers)
        Expanded(child: EdButton(label: s.makeOffer, tag: Formatters.amount(l.price), square: true, expand: true, onPressed: () => showOfferSheet(context, l))),
      if (!l.isReserved && !l.openToOffers) const Spacer(),
      EdButton(label: s.chat, icon: AppIcons.chat, style: EdButtonStyle.ghost, onPressed: openChat),
    ]);
  }
}
