import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/saved_search.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/inputs/selection_controls.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/segmented_tabs.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../search/presentation/controllers/listing_search_controller.dart';
import '../controllers/favorites_controller.dart';

enum SavedTab {
  fav,
  searches,
  res;

  static SavedTab fromName(String? name) => values.firstWhere((t) => t.name == name, orElse: () => fav);
}

/// Saved tab: favourites with price drops, saved searches with alerts,
/// reservations with deadlines.
class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key, this.initialTab = SavedTab.fav, this.previewEmpty = false});
  final SavedTab initialTab;

  /// Shows the empty favourites state without deleting anything (states index).
  final bool previewEmpty;

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  late SavedTab _tab = widget.initialTab;
  late bool _previewEmpty = widget.previewEmpty;

  @override
  void didUpdateWidget(SavedScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab;
    if (old.previewEmpty != widget.previewEmpty) _previewEmpty = widget.previewEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final favIds = context.watch<FavoritesController>().ids;
    final favs = _previewEmpty ? const <Listing>[] : context.watch<ListingRepository>().byIds(favIds);
    final searches = context.watch<ListingSearchController>().savedSearches;
    final reservations = context.watch<ConversationsController>().reservations;
    return AppScaffold(
      hasDock: true,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverPad(top: AppSpacing.md, child: Semantics(header: true, child: Text(s.savedHeadline, style: t.display1.copyWith(fontSize: 30)))),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: SegmentedTabs<SavedTab>(
              selected: _tab,
              onChanged: (v) => setState(() {
                _tab = v;
                _previewEmpty = false;
              }),
              tabs: [
                SegmentTab(SavedTab.fav, s.tabFavourites, count: favs.length),
                SegmentTab(SavedTab.searches, s.tabSearches, count: searches.length),
                SegmentTab(SavedTab.res, s.tabReserved, count: reservations.length),
              ],
            ),
          ),
        ),
        switch (_tab) {
          SavedTab.fav => favs.isEmpty
              ? SliverToBoxAdapter(
                  child: StateView(
                    meta: s.favouritesZero,
                    icon: AppIcons.heart,
                    title: s.nothingSaved,
                    body: s.nothingSavedBody,
                    actions: [AppButton.secondary(label: s.browseForYou, size: AppButtonSize.small, onPressed: () => context.go(Routes.home))],
                  ),
                )
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
                  sliver: SliverList.separated(
                    itemCount: favs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.smd),
                    itemBuilder: (context, i) => _FavouriteRow(listing: favs[i]),
                  ),
                ),
          SavedTab.searches => searches.isEmpty
              ? SliverToBoxAdapter(
                  child: StateView(
                    icon: AppIcons.bell,
                    title: s.noSearches,
                    body: s.noSearchesBody,
                    actions: [AppButton.secondary(label: s.startSearching, size: AppButtonSize.small, onPressed: () => context.push(Routes.search))],
                  ),
                )
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
                  sliver: SliverList.separated(
                    itemCount: searches.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.lg),
                    itemBuilder: (context, i) => _SavedSearchCard(search: searches[i]),
                  ),
                ),
          SavedTab.res => SliverPad(top: AppSpacing.lg, child: const _Reservations()),
        },
      ],
    );
  }
}

class _FavouriteRow extends StatelessWidget {
  const _FavouriteRow({required this.listing});
  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    final l = listing;
    final wilaya = context.read<ReferenceRepository>().wilaya(l.wilayaId);
    return Dismissible(
      key: ValueKey('fav-${l.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(color: c.errorBg, borderRadius: AppRadius.cardAll),
        child: AppIcon(AppIcons.trash, color: c.error),
      ),
      onDismissed: (_) {
        context.read<FavoritesController>().toggle(l.id);
        AppToast.show(context, context.stringsNow.removedFromSaved, icon: AppIcons.heart);
      },
      child: ListingRowCard(
        listing: l,
        onTap: () => context.push(Routes.product(l.id)),
        subtitle: Text.rich(
          TextSpan(style: t.caption, children: [
            TextSpan(text: '${context.loc(l.subtitle)} · ${context.loc(wilaya.name)}'),
            if (l.wasPrice != null) ...[
              const TextSpan(text: ' · '),
              TextSpan(text: Formatters.amount(l.wasPrice!), style: t.numOf(t.caption).copyWith(decoration: TextDecoration.lineThrough)),
            ],
          ]),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          PriceText(l.price),
          const SizedBox(height: 6),
          if (l.dropPercent != null)
            TagLabel(text: '−${l.dropPercent}%', tone: LabelTone.solid, icon: AppIcons.priceDrop, numeric: true)
          else
            StatusLabel(StatusKind.ofListing(l.status)),
        ]),
      ),
    );
  }
}

class _SavedSearchCard extends StatelessWidget {
  const _SavedSearchCard({required this.search});
  final SavedSearch search;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final ctrl = context.read<ListingSearchController>();
    return Stack(clipBehavior: Clip.none, children: [
      Positioned(
        left: 14,
        right: 14,
        bottom: -8,
        top: 8,
        child: Container(decoration: BoxDecoration(color: c.surface2, borderRadius: AppRadius.cardAll, border: Border.all(color: c.line))),
      ),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.cardAll, border: Border.all(color: c.line), boxShadow: AppShadows.card(c)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(search.newMatches > 0 ? '${s.savedSearch} · ${s.newCount(search.newMatches)}' : s.savedSearch, style: t.meta)),
            AppSwitch(value: search.alertsOn, semanticLabel: '${s.alerts}: ${search.query}', onChanged: (_) => ctrl.toggleAlerts(search.id)),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Text(search.query, style: t.display2.copyWith(fontSize: 28)),
          const SizedBox(height: 4),
          Text(search.summary, style: t.caption),
          const SizedBox(height: AppSpacing.md),
          Row(children: [
            AppButton.secondary(
              label: s.seeResults,
              size: AppButtonSize.small,
              onPressed: () {
                ctrl.runSaved(search);
                context.push(Routes.results);
              },
            ),
            const Spacer(),
            AppIconButton(
              icon: AppIcons.trash,
              style: AppIconButtonStyle.ghost,
              semanticLabel: s.deleteSearch,
              onPressed: () {
                ctrl.deleteSavedSearch(search.id);
                AppToast.show(context, s.searchDeleted, icon: AppIcons.trash);
              },
            ),
          ]),
        ]),
      ),
    ]);
  }
}

class _Reservations extends StatelessWidget {
  const _Reservations();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final deals = context.watch<ConversationsController>();
    final repo = context.watch<ListingRepository>();
    final users = context.read<UserRepository>();
    if (deals.reservations.isEmpty) {
      return StateView(padding: EdgeInsets.zero, icon: AppIcons.clock, title: s.noReservations, body: s.noReservationsBody);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final r in deals.reservations) ...[
        Builder(builder: (context) {
          final l = repo.byId(r.listingId);
          final seller = users.byId(l.sellerId);
          final meeting = r.meetingAgreed ? deals.agreedMeeting(r.conversationId) : null;
          final places = context.read<ReferenceRepository>().meetingPlaces;
          return ListingRowCard(
            listing: l,
            onTap: () => context.push(Routes.reservation(l.id)),
            subtitle: Text('${seller.name} · ${Formatters.amount(l.price)} ${s.currency}', style: t.caption),
            trailing: const StatusLabel(StatusKind.reserved),
            footer: Row(children: [
              AppIcon(AppIcons.clock, size: 13, color: c.textSecondary),
              const SizedBox(width: 6),
              Expanded(child: Text(
                meeting == null
                    ? s.noMeetingYet
                    : s.meetAt(s.weekdayTime(meeting.at), context.loc(places[meeting.placeIndex.clamp(0, places.length - 1)].name).split(',').first),
                style: t.caption,
              )),
              NumText('${r.hoursLeft} h', style: t.caption),
            ]),
          );
        }),
        const SizedBox(height: AppSpacing.smd),
      ],
      Semantics(
        container: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: c.surface2, borderRadius: AppRadius.cardAll),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(s.reservedTotal, style: t.small)), PriceText(deals.reservedTotal)]),
            const SizedBox(height: 4),
            Text(s.payEachMeeting, style: t.caption),
          ]),
        ),
      ),
    ]);
  }
}
