import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/buttons/favourite_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/star_rating.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/indicators/status_path.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/feedback/not_found_view.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/bottom_action_bar.dart';
import '../../../../shared/widgets/layout/map_placeholder.dart';
import '../../../../shared/widgets/layout/pressable.dart';
import '../../../../shared/widgets/layout/section_header.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../home/presentation/controllers/home_controller.dart';
import '../../../home/presentation/widgets/why_sheet.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../search/presentation/controllers/listing_search_controller.dart';
import '../widgets/offer_sheet.dart';
import '../widgets/price_check_card.dart';
import '../widgets/report_sheet.dart';
import '../../../../core/utils/share_link.dart';

/// Product detail: immersive plate gallery, editorial name, price context,
/// trust (seller, price check, handover path) before action.
class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.listingId});
  final String listingId;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  final _pages = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeController>().recordView(widget.listingId);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final repo = context.watch<ListingRepository>();
    final l = repo.maybeById(widget.listingId);
    if (l == null) {
      return NotFoundView(message: s.notAvailable);
    }
    final ref = context.read<ReferenceRepository>();
    final cat = ref.category(l.categoryId);
    final wilaya = ref.wilaya(l.wilayaId);
    final mine = l.sellerId == UserRepository.meId;
    final r = l.priceRange;
    final fair = r.isFair(l.price);
    final fairLabel = !fair ? s.aboveTypical : r.isBelow(l.price) ? s.belowTypical : s.fairPrice;
    final similar = repo.similarTo(l);
    final stage = l.isSold ? 3 : l.isReserved ? 1 : 0;
    final photos = l.photoCount.clamp(1, 8);
    final title = context.loc(l.title);

    return AppScaffold(
      topSafeArea: false,
      bottomBar: _ActionBar(listing: l, mine: mine),
      slivers: [
        SliverToBoxAdapter(
          child: Stack(children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
              child: SizedBox(
                height: AppDimensions.productGalleryHeight,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: photos,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => context.push(Routes.gallery(l.id, i)),
                    child: ItemPlate.listing(l, variant: i, borderRadius: BorderRadius.zero, semanticLabel: '$title, ${s.photoOf(i + 1, photos)}'),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: MediaQuery.paddingOf(context).top + 8,
              start: 14,
              end: 14,
              child: Row(children: [
                const AppBackButton(style: AppIconButtonStyle.glass),
                const Spacer(),
                AppIconButton(
                  icon: AppIcons.share,
                  style: AppIconButtonStyle.glass,
                  semanticLabel: s.share,
                  onPressed: () => ShareLinks.copy(context, ShareLinks.listing(widget.listingId)),
                ),
                const SizedBox(width: AppSpacing.sm),
                FavouriteButton(listingId: l.id),
              ]),
            ),
            Positioned(
              bottom: 16,
              left: 0,
              right: 0,
              child: ExcludeSemantics(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < photos; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: i == _page ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: c.textPrimary.withValues(alpha: i == _page ? .7 : .2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                ]),
              ),
            ),
            PositionedDirectional(
              bottom: 12,
              end: 14,
              child: Semantics(
                button: true,
                label: s.openGallery,
                child: GestureDetector(
                  onTap: () => context.push(Routes.gallery(l.id, _page)),
                  child: TagLabel(text: '${_page + 1}/$photos', tone: LabelTone.glass, icon: AppIcons.image, numeric: true, height: 28),
                ),
              ),
            ),
          ]),
        ),
        SliverPad(
          top: 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('${context.loc(cat.label)} · ${Formatters.catalogue(l.catalogueNo)}', style: t.meta)),
              StatusLabel(StatusKind.ofListing(l.status)),
            ]),
            const SizedBox(height: AppSpacing.sm),
            Semantics(header: true, child: Text(context.loc(l.title), style: t.display2)),
            const SizedBox(height: AppSpacing.xs),
            Text(context.loc(l.subtitle), style: t.small),
            const SizedBox(height: AppSpacing.lg),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              PriceText.large(l.price),
              if (l.wasPrice != null) ...[
                const SizedBox(width: AppSpacing.smd),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(Formatters.amount(l.wasPrice!),
                      style: t.numOf(t.small).copyWith(color: c.textTertiary, decoration: TextDecoration.lineThrough, decorationColor: c.textTertiary)),
                ),
              ],
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: TagLabel(text: fairLabel, tone: fair ? LabelTone.success : LabelTone.error, height: 26),
              ),
            ]),
            const SizedBox(height: AppSpacing.xxl),
            _SellerCard(sellerId: l.sellerId),
            const SizedBox(height: AppSpacing.md),
            _Facts(items: [
              (s.condition, context.loc(l.condition.label)),
              (
                l.attributes.isNotEmpty ? context.loc(l.attributes.first.label) : s.area,
                l.attributes.isNotEmpty ? context.loc(l.attributes.first.value) : context.loc(wilaya.name),
              ),
              (s.listed, s.daysAgo(l.postedDaysAgo)),
            ]),
            const SizedBox(height: AppSpacing.md),
            PriceCheckCard(listing: l),
            const SizedBox(height: AppSpacing.section),
            AccentText(s.aboutItem, style: t.title2),
            const SizedBox(height: AppSpacing.sm),
            Text(context.loc(l.description), style: t.body),
            const SizedBox(height: AppSpacing.md),
            SpecList.text(context, [
              (s.condition, context.loc(l.condition.label)),
              for (final a in l.attributes) (context.loc(a.label), context.loc(a.value)),
            ]),
            if (l.reason != null) ...[
              const SizedBox(height: AppSpacing.md),
              AppBanner(icon: AppIcons.spark, tone: BannerTone.info, title: s.whySeeing, body: context.loc(l.reason!.label), onTap: () => showWhySheet(context)),
            ],
            const SizedBox(height: AppSpacing.section),
            AccentText(s.whereToMeet, style: t.title2),
            const SizedBox(height: AppSpacing.md),
            const MapPlaceholder(),
            const SizedBox(height: AppSpacing.sm),
            Row(children: [
              AppIcon(AppIcons.pin, size: 16, color: c.textSecondary),
              const SizedBox(width: 6),
              Flexible(child: Text(mine ? '${s.myDistrict}, ${context.loc(wilaya.name)}' : '${context.loc(wilaya.name)} · ${l.distanceKm} km', style: t.small)),
              const Spacer(),
              Flexible(child: Text(s.exactSpotAfter, style: t.caption, textAlign: TextAlign.end)),
            ]),
            const SizedBox(height: AppSpacing.section),
            AccentText(s.howItStands, style: t.title2),
            const SizedBox(height: AppSpacing.md),
            StatusPath(stage: stage),
          ]),
        ),
        if (similar.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: SectionHeader(
              title: s.similarItems,
              actionLabel: s.seeAll,
              onAction: () {
                context.read<ListingSearchController>().browseCategory(l.categoryId);
                context.push(Routes.results);
              },
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 196,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                itemCount: similar.length,
                separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
                itemBuilder: (_, i) => RailCard(listing: similar[i], onTap: () => context.push(Routes.product(similar[i].id))),
              ),
            ),
          ),
        ],
        if (!mine)
          SliverPad(
            top: AppSpacing.md,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.text(label: s.reportListing, icon: AppIcons.flag, onPressed: () => showReportSheet(context, listingId: l.id)),
            ),
          ),
      ],
    );
  }
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({required this.sellerId});
  final String sellerId;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final u = context.read<UserRepository>().byId(sellerId);
    return Pressable(
      semanticLabel: '${u.name}, ${u.rating.toStringAsFixed(1)}, ${u.handovers} ${s.handovers}',
      onTap: () => context.push(Routes.seller(u.id)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.cardAll, border: Border.all(color: c.line), boxShadow: AppShadows.card(c)),
        child: Row(children: [
          Avatar(asset: u.avatar, name: u.name, size: 44),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(u.name, style: t.title3, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (u.isVerified) ...[const SizedBox(width: 6), const StatusLabel(StatusKind.verified)],
              ]),
              const SizedBox(height: 4),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                StarRating(rating: u.rating),
                NumText(u.rating.toStringAsFixed(1), style: t.caption),
                Text('· ', style: t.caption),
                NumText('${u.handovers}', style: t.caption),
                Text('${s.handovers} · ${s.replies} ${u.responseTime}', style: t.caption),
              ]),
            ]),
          ),
          AppIcon(AppIcons.forward, size: 16, color: c.textTertiary),
        ]),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.listing, required this.mine});
  final Listing listing;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final l = listing;
    if (mine) {
      return BottomActionBar(children: [
        AppButton.secondary(label: s.viewInMe, icon: AppIcons.user, expand: true, onPressed: () => context.go(Routes.me)),
      ]);
    }
    if (l.isSold) {
      return BottomActionBar(children: [
        AppButton.secondary(
          label: s.seeSimilar,
          expand: true,
          onPressed: () {
            context.read<ListingSearchController>().browseCategory(l.categoryId);
            context.push(Routes.results);
          },
        ),
      ]);
    }
    // The hold end is only known for reservations I am part of.
    final holdEnd = l.isReserved ? context.read<ConversationsController>().holdEndFor(l.id) : null;
    void openChat() {
      final id = context.read<ConversationsController>().openThreadFor(l);
      context.push(Routes.conversation(id));
    }

    return BottomActionBar(children: [
      AppButton.secondary(label: s.chat, icon: AppIcons.chat, onPressed: openChat),
      if (l.isReserved)
        AppButton.commit(label: holdEnd == null ? s.statusReserved : s.reservedUntil(s.weekdayName(holdEnd.weekday)), icon: AppIcons.lock, expand: true, onPressed: null)
      else if (l.openToOffers)
        AppButton.commit(label: s.makeOffer, tag: Formatters.amount(l.price), expand: true, onPressed: () => showOfferSheet(context, l)),
    ]);
  }
}

/// Three label/value cells under the seller card.
class _Facts extends StatelessWidget {
  const _Facts({required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(AppRadius.tile)),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: IntrinsicHeight(
        child: Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) VerticalDivider(color: c.line2, width: 1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(items[i].$1, style: t.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(items[i].$2, style: t.title3.copyWith(fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
