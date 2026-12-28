import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_gradients.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/mock/mock_curation.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/reference_data.dart';
import '../../../../data/remote/api_exception.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/cards/listing_grid_row.dart';
import '../../../../shared/widgets/dialogs/wilaya_sheet.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/gem_badge.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart' show NumText;
import '../../../../shared/widgets/indicators/progress.dart';
import '../../../../shared/widgets/indicators/skeleton.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/inputs/search_pill.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/pressable.dart';
import '../../../../shared/widgets/layout/section_header.dart';
import '../../../listings/logic/listing_cubit.dart';
import '../../../notifications/presentation/controllers/notifications_controller.dart';
import '../../../onboarding/presentation/controllers/session_controller.dart';
import '../../../search/presentation/controllers/listing_search_controller.dart';
import '../../../search/presentation/widgets/filters_sheet.dart';
import '../../../sell/presentation/controllers/sell_controller.dart';
import '../controllers/home_controller.dart';
import '../widgets/home_skeleton.dart';
import '../widgets/why_sheet.dart';

/// Home · For You: greeting, headline, search, categories, then a rhythm of
/// rails, grid, promo and lists. Pull to refresh replays the skeleton.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<HomeController>().ensureLoaded();
      // First visit: ask the backend for the latest listings.
      final listings = context.read<ListingCubit>();
      if (listings.state is ListingInitial) listings.load();
    });
  }

  Future<void> _refresh() async {
    final listings = context.read<ListingCubit>();
    await Future.wait([context.read<HomeController>().refresh(), listings.load()]);
  }

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeController>();
    return AppScaffold(
      hasDock: true,
      onRefresh: _refresh,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        if (home.loading)
          const SliverToBoxAdapter(child: HomeSkeleton())
        else
          const SliverToBoxAdapter(child: _HomeFeed()),
      ],
    );
  }
}

void _openListing(BuildContext context, Listing l) => context.push(Routes.product(l.id));

void _openCategory(BuildContext context, String? categoryId) {
  context.read<ListingSearchController>().browseCategory(categoryId);
  context.push(Routes.results);
}

class _HomeFeed extends StatelessWidget {
  const _HomeFeed();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final listings = context.watch<ListingRepository>();
    final ref = context.read<ReferenceRepository>();
    final home = context.watch<HomeController>();
    final heroes = listings.byIds(MockCuration.featured);
    final picked = listings.byIds(MockCuration.pickedForYou);
    final recent = listings.byIds(home.recentlyViewed);
    final budget = listings.underBudget().take(6).toList();
    final near = listings.nearby(6).take(3).toList();
    final badges = <Widget>[
      GemBadge(text: s.hiddenGem, icon: AppIcons.spark),
      TagLabel(text: s.priceDrop, tone: LabelTone.glass, icon: AppIcons.priceDrop),
      TagLabel(text: s.newToday, tone: LabelTone.glass),
      TagLabel(text: context.loc(ItemCondition.likeNew.label), tone: LabelTone.glass),
    ];
    final cats = ref.categories;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Greeting(),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.xxl, AppSpacing.screen, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(header: true, child: AccentText(s.homeHeadline, style: t.display1)),
          const SizedBox(height: AppSpacing.lg),
          SearchPill(
            placeholder: s.searchObjects(Formatters.amount(MockCuration.totalObjects)),
            onTap: () => context.push(Routes.search),
            filterLabel: s.filters,
            onFilter: () async {
              final applied = await showFiltersSheet(context);
              if (applied && context.mounted) context.push(Routes.results);
            },
          ),
        ]),
      ),
      const SizedBox(height: AppSpacing.lg),
      ChipScroller(children: [
        AppChip(label: s.all, selected: true, onTap: () => _openCategory(context, null)),
        AppChip(label: s.edAllCategories, icon: AppIcons.grid, onTap: () => context.push(Routes.categories)),
        for (final c in cats.take(5)) AppChip(label: context.loc(c.label), icon: c.icon, onTap: () => _openCategory(context, c.id)),
        AppChip(label: s.moreCount(cats.length - 5), onTap: () => context.push(Routes.categories)),
      ]),
      SectionHeader(title: s.featuredThisWeek, actionLabel: s.seeAll, onAction: () => context.push(Routes.collection('winter'))),
      _Rail(
        height: 388,
        children: [
          for (var i = 0; i < heroes.length; i++) HeroListingCard(listing: heroes[i], badge: badges[i % badges.length], onTap: () => _openListing(context, heroes[i])),
        ],
      ),
      const _DraftWidget(),
      const _JustListed(),
      SectionHeader(title: s.pickedForYou, actionLabel: s.whyThese, onAction: () => showWhySheet(context)),
      _Grid(listings: picked),
      const SizedBox(height: AppSpacing.xxl),
      const _Promo(),
      if (recent.isNotEmpty) ...[
        SectionHeader(
          title: s.recentlyViewed,
          actionLabel: s.clear,
          onAction: () {
            context.read<HomeController>().clearRecent();
            AppToast.show(context, s.recentCleared);
          },
        ),
        _Rail(height: 196, children: [for (final l in recent) RailCard(listing: l, onTap: () => _openListing(context, l))]),
      ],
      SectionHeader(title: s.trendingCategories, actionLabel: s.all, onAction: () => context.push(Routes.categories)),
      _Bento(categories: [for (final id in MockCuration.trendingCategories) ref.category(id)]),
      SectionHeader(
        title: '${s.under} ${Formatters.amount(MockCuration.budgetLimit)} ${s.currency}',
        actionLabel: s.seeAll,
        onAction: () => context.push(Routes.collection('budget')),
      ),
      _Rail(height: 196, children: [for (final l in budget) RailCard(listing: l, onTap: () => _openListing(context, l))]),
      SectionHeader(title: s.newNearYou, actionLabel: s.map, onAction: () => context.push(Routes.collection('near'))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: Column(children: [for (final l in near) CatalogueLine(listing: l, onTap: () => _openListing(context, l))]),
      ),
      SectionHeader(title: s.collectionWinter),
      const _CollectionCard(),
      const SizedBox(height: AppSpacing.xxl),
    ]);
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final me = context.read<UserRepository>().me;
    final session = context.watch<SessionController>();
    final wilaya = context.read<ReferenceRepository>().wilaya(session.wilayaId);
    final unread = context.select<NotificationsController, int>((n) => n.unreadCount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
      child: Row(children: [
        Avatar(asset: me.avatar, name: me.name, size: AppDimensions.avatar),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s.greeting(AppClock.now().hour)}, ${session.displayName.split(' ').first}', style: t.caption),
            Semantics(
              button: true,
              label: '${s.changeWilaya}: ${context.loc(wilaya.name)}',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: AppRadius.pillAll,
                onTap: () async {
                  final id = await showWilayaSheet(context, selectedId: session.wilayaId);
                  if (id != null && context.mounted) context.read<SessionController>().setWilaya(id);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    AppIcon(AppIcons.pin, size: 14, color: context.colors.textPrimary),
                    const SizedBox(width: 4),
                    Text(context.loc(wilaya.name), style: t.title3),
                    const SizedBox(width: 4),
                    AppIcon(AppIcons.chevronDown, size: 14, color: context.colors.textPrimary),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        AppIconButton(icon: AppIcons.search, semanticLabel: s.search, onPressed: () => context.push(Routes.search)),
        const SizedBox(width: AppSpacing.sm),
        AppIconButton(icon: AppIcons.bell, semanticLabel: s.notifications, badge: unread == 0 ? null : unread, onPressed: () => context.push(Routes.notifications)),
      ]),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.children, required this.height});
  final List<Widget> children;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, 0, AppSpacing.screen, 12),
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
          itemBuilder: (_, i) => Align(alignment: Alignment.topCenter, child: children[i]),
        ),
      );
}

class _Grid extends StatelessWidget {
  const _Grid({required this.listings});
  final List<Listing> listings;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < listings.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: ListingGridRow(
          left: listings[i],
          right: i + 1 < listings.length ? listings[i + 1] : null,
          onOpen: (l) => _openListing(context, l),
        ),
      ));
    }
    return Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen), child: Column(children: rows));
  }
}

class _DraftWidget extends StatelessWidget {
  const _DraftWidget();

  @override
  Widget build(BuildContext context) {
    final sell = context.watch<SellController>();
    final failed = sell.savedDrafts.where((d) => d.uploadFailed).toList();
    if (failed.isEmpty) return const SizedBox.shrink();
    final d = failed.first;
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
      child: Pressable(
        semanticLabel: '${s.finishListing}, ${context.loc(d.title)}',
        onTap: () {
          context.read<SellController>().showFailedUpload(d, context.stringsNow.of(d.title));
          context.push(Routes.sellUpload);
        },
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.card),
          decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.cardAll, border: Border.all(color: c.line), boxShadow: AppShadows.card(c)),
          child: Row(children: [
            ProgressRing(value: SellController.failedUploadOverall),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.finishListing, style: t.title3),
                const SizedBox(height: 2),
                Text('${context.loc(d.title)} · ${s.photosUploaded(SellController.failedUploadDone, SellController.failedUploadProgress.length)}', style: t.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: AppSpacing.sm),
            const StatusLabel(StatusKind.retrying),
          ]),
        ),
      ),
    );
  }
}

/// "Just listed": the newest listings stored on the Iterra backend, read
/// from [ListingCubit] (loading lines, error with retry, empty, list).
class _JustListed extends StatelessWidget {
  const _JustListed();

  static const _maxLines = 5;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(title: s.justListed),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
        child: BlocBuilder<ListingCubit, ListingState>(
          builder: (context, state) {
            final items = state.listings.take(_maxLines).toList();
            return switch (state) {
              ListingFailure(:final kind) when items.isEmpty => AppBanner(
                  icon: AppIcons.wifiOff,
                  tone: BannerTone.warning,
                  title: s.listingsUnavailable,
                  body: switch (kind) {
                    ApiErrorKind.network || ApiErrorKind.timeout => s.listingsUnavailableNetwork,
                    _ => s.listingsUnavailableServer,
                  },
                  actions: [AppLinkButton(label: s.tryAgain, onPressed: () => context.read<ListingCubit>().load())],
                ),
              ListingInitial() || ListingLoading() when items.isEmpty => Semantics(
                  label: s.justListedLoading,
                  child: Column(children: [
                    for (var i = 0; i < 3; i++)
                      const Padding(padding: EdgeInsets.symmetric(vertical: AppSpacing.sm), child: Skeleton(height: 56)),
                  ]),
                ),
              ListingLoaded() when items.isEmpty => Text(s.justListedEmpty, style: context.text.caption),
              _ => Column(children: [
                  for (final l in items) CatalogueLine(listing: l, onTap: () => _openListing(context, l)),
                ]),
            };
          },
        ),
      ),
    ]);
  }
}

class _Promo extends StatelessWidget {
  const _Promo();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Pressable(
        semanticLabel: s.promoTitle,
        onTap: () => context.go(Routes.sell),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
          decoration: BoxDecoration(gradient: AppGradients.plum, borderRadius: BorderRadius.circular(AppRadius.panel), boxShadow: AppShadows.promo),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.promoTitle, style: t.title2.copyWith(color: c.onPrimary)),
                const SizedBox(height: 6),
                Text(s.promoBody, style: t.small.copyWith(color: c.onPrimary.withValues(alpha: .78))),
              ]),
            ),
            const SizedBox(width: AppSpacing.md),
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: c.onPrimary, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: AppIcon(AppIcons.arrowUpRight, size: 20, color: c.primary),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Bento extends StatelessWidget {
  const _Bento({required this.categories});
  final List<Category> categories;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    Widget cell(int i) {
      final cat = categories[i];
      final tint = c.tint(CategoryTint.of(cat.tint));
      return Expanded(
        child: Pressable(
          semanticLabel: '${context.loc(cat.label)}, ${Formatters.amount(cat.count)} ${s.items}',
          onTap: () => _openCategory(context, cat.id),
          child: Container(
            height: i == 0 ? 168 : 124,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint.top, tint.bottom]),
            ),
            child: Stack(children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.loc(cat.label), style: t.title3),
                Text(i == 0 ? s.plusThisWeek : s.items, style: t.caption),
              ]),
              PositionedDirectional(bottom: 0, start: 0, child: NumText(Formatters.amount(cat.count), style: t.statValue.copyWith(fontSize: 22))),
              PositionedDirectional(bottom: 0, end: 0, child: AppIcon(cat.icon, size: 26, color: tint.icon)),
            ]),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [cell(0), const SizedBox(width: AppSpacing.md), cell(1)]),
        const SizedBox(height: AppSpacing.md),
        Row(children: [cell(2), const SizedBox(width: AppSpacing.md), cell(3)]),
      ]),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final items = context.read<ListingRepository>().byIds(MockCuration.winterCoats.take(6));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      child: Pressable(
        semanticLabel: s.coatsWorth,
        onTap: () => context.push(Routes.collection('winter')),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(AppRadius.panel), border: Border.all(color: c.line), boxShadow: AppShadows.card(c)),
          child: Column(children: [
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 4 / 5,
              children: [for (final l in items) ItemPlate.listing(l, borderRadius: BorderRadius.circular(AppRadius.sm), iconScale: .3)],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 4, 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.coatsWorth, style: t.title3),
                    const SizedBox(height: 2),
                    Text('${s.editedByIterra} · ${MockCuration.winterCoats.length} ${s.objects}', style: t.caption),
                  ]),
                ),
                Container(
                  width: AppDimensions.iconButton,
                  height: AppDimensions.iconButton,
                  decoration: BoxDecoration(color: c.selected, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: AppIcon(AppIcons.arrowUpRight, size: 18, color: c.onSelected),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
