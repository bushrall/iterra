import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/reservation.dart';
import '../../../data/models/saved_search.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/saved/presentation/controllers/favorites_controller.dart';
import '../../../features/saved/presentation/screens/saved_screen.dart' show SavedTab;
import '../../../features/search/presentation/controllers/listing_search_controller.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../../shared/widgets/indicators/status_label.dart';
import '../../../shared/widgets/inputs/selection_controls.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_deals.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_products.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// Saved: one oversized word, tabs as chips with superscript counts, then
/// favourites as an irregular grid of photographs (heart to remove), saved
/// searches as large type with alerts, reservations with their deadlines.
class EdSavedScreen extends StatefulWidget {
  const EdSavedScreen({super.key, this.initialTab = SavedTab.fav, this.previewEmpty = false});
  final SavedTab initialTab;
  final bool previewEmpty;

  @override
  State<EdSavedScreen> createState() => _EdSavedScreenState();
}

class _EdSavedScreenState extends State<EdSavedScreen> {
  late SavedTab _tab = widget.initialTab;
  late bool _previewEmpty = widget.previewEmpty;

  @override
  void didUpdateWidget(EdSavedScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab;
    if (old.previewEmpty != widget.previewEmpty) _previewEmpty = widget.previewEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final favIds = context.watch<FavoritesController>().ids;
    final favs = _previewEmpty ? const <Listing>[] : context.watch<ListingRepository>().byIds(favIds);
    final searches = context.watch<ListingSearchController>().savedSearches;
    final deals = context.watch<ConversationsController>();
    final reserved = deals.reservations.length + deals.pendingReservations.length;
    void select(SavedTab t) => setState(() {
          _tab = t;
          _previewEmpty = false;
        });
    return EdScaffold(
      hasNav: true,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.lg, EdSpace.gutter, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(edPlain(s.savedHeadline), style: ed.t.lead.copyWith(fontWeight: FontWeight.w500)),
              EdMegaLines(s.navSaved.toLowerCase(), style: ed.t.mega.copyWith(fontSize: 96), semanticsLabel: s.savedHeadline),
            ]),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.lg)),
        SliverToBoxAdapter(
          child: EdChipRow(children: [
            EdChip(label: s.tabFavourites, count: favs.length, selected: _tab == SavedTab.fav, onTap: () => select(SavedTab.fav)),
            EdChip(label: s.tabSearches, count: searches.length, selected: _tab == SavedTab.searches, onTap: () => select(SavedTab.searches)),
            EdChip(label: s.tabReserved, count: reserved, selected: _tab == SavedTab.res, onTap: () => select(SavedTab.res)),
          ]),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.xl)),
        SliverToBoxAdapter(
          child: AnimatedSwitcher(
            duration: EdMotion.of(context, EdMotion.medium),
            switchInCurve: EdMotion.ease,
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: switch (_tab) {
                SavedTab.fav => favs.isEmpty
                    ? EdEmptyState(
                        kicker: s.favouritesZero,
                        title: s.nothingSaved,
                        body: s.nothingSavedBody,
                        actions: [EdButton(label: s.browseForYou, height: 46, onPressed: () => context.go(Routes.home))],
                      )
                    : EdMosaic(listings: favs, showFavourite: true, onOpen: (l) => context.push(Routes.product(l.id))),
                SavedTab.searches => searches.isEmpty
                    ? EdEmptyState(
                        title: s.noSearches,
                        body: context.isLive ? s.noSearchesLive : s.noSearchesBody,
                        actions: [EdButton(label: s.startSearching, height: 46, onPressed: () => context.push(Routes.search))],
                      )
                    : Column(children: [for (var i = 0; i < searches.length; i++) _SearchBlock(search: searches[i], index: i)]),
                SavedTab.res => const _Reservations(),
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _SearchBlock extends StatelessWidget {
  const _SearchBlock({required this.search, required this.index});
  final SavedSearch search;
  final int index;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final ctrl = context.watch<ListingSearchController>();
    final fresh = ctrl.newMatches(search);
    return Container(
      margin: const EdgeInsets.fromLTRB(EdSpace.gutter, 0, EdSpace.gutter, EdSpace.lg),
      padding: const EdgeInsets.fromLTRB(20, 14, 10, 18),
      decoration: BoxDecoration(color: ed.c.surface, borderRadius: BorderRadius.circular(EdRadius.image)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(edIndex(index + 1), style: ed.t.index),
          const SizedBox(width: 12),
          Expanded(child: EdLabel(fresh > 0 ? '${s.savedSearch} · ${s.newCount(fresh)}' : s.savedSearch, color: ed.c.ink3)),
          // The backend sends no alerts for searches: the live app counts here.
          if (!context.isLive) AppSwitch(value: search.alertsOn, semanticLabel: '${s.alerts}: ${search.query}', onChanged: (_) => ctrl.toggleAlerts(search.id)),
        ]),
        const SizedBox(height: 6),
        Text(search.query, style: ed.t.display.copyWith(fontSize: 38)),
        const SizedBox(height: 4),
        Text(search.summary, style: ed.t.small.copyWith(color: ed.c.ink3)),
        const SizedBox(height: EdSpace.lg),
        Row(children: [
          EdButton(
            label: s.seeResults,
            height: 42,
            trailingIcon: AppIcons.forward,
            onPressed: () {
              ctrl.runSaved(search);
              context.push(Routes.results);
            },
          ),
          const Spacer(),
          EdCircleButton(
            icon: AppIcons.trash,
            style: EdCircleStyle.plain,
            semanticLabel: s.deleteSearch,
            onPressed: () {
              ctrl.deleteSavedSearch(search.id);
              AppToast.show(context, s.searchDeleted, icon: AppIcons.trash);
            },
          ),
        ]),
      ]),
    );
  }
}

class _Reservations extends StatelessWidget {
  const _Reservations();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final deals = context.watch<ConversationsController>();
    final repo = context.watch<ListingRepository>();
    final users = context.watch<UserRepository>();
    final places = context.read<ReferenceRepository>().meetingPlaces;
    final pending = deals.pendingReservations;
    final past = deals.pastReservations;
    if (deals.reservations.isEmpty && pending.isEmpty && past.isEmpty) {
      return EdEmptyState(title: s.noReservations, body: context.isLive ? s.noReservationsLive : s.noReservationsBody);
    }
    final now = AppClock.now();
    // Every one of them, whatever its state, opens its own page.
    Widget line(Reservation r, String meta, String detail) {
      final l = repo.byId(r.listingId);
      return EdLine(
        listing: l,
        meta: '${users.byId(l.sellerId).name} · $meta',
        detail: [if (r.variant case final v?) context.loc(v.label), if (r.quantity > 1) s.units(r.quantity), detail].join(' · '),
        trailing: context.isLive ? StatusLabel(StatusKind.ofReservation(r.status)) : null,
        onTap: () => context.push(Routes.reservation(l.id)),
      );
    }

    Widget section(String title) => Padding(
          padding: const EdgeInsets.only(top: EdSpace.lg, bottom: 4),
          child: Semantics(header: true, child: EdLabel(title, color: ed.c.ink3)),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (pending.isNotEmpty) section(s.awaitingSeller),
        for (final r in pending) line(r, s.hoursShort(r.hoursLeft), '${s.answerUntil} ${s.relativeDayTime(r.heldUntil, now)}'),
        if (pending.isNotEmpty && deals.reservations.isNotEmpty) section(s.heldForYou),
        for (final r in deals.reservations)
          Builder(builder: (context) {
            final meeting = r.meetingAgreed ? deals.agreedMeeting(r.conversationId) : null;
            return line(
              r,
              s.hoursShort(r.hoursLeft),
              meeting == null
                  ? s.noMeetingYet
                  : s.meetAt(s.weekdayTime(meeting.at), meeting.place ?? context.loc(places[meeting.placeIndex.clamp(0, places.length - 1)].name).split(',').first),
            );
          }),
        if (deals.reservations.isNotEmpty) ...[
          const SizedBox(height: EdSpace.xl),
          Semantics(
            container: true,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: EdLabel(s.reservedTotal, color: ed.c.ink3)),
              Text.rich(TextSpan(children: [
                TextSpan(text: Formatters.amount(deals.reservedTotal), style: ed.t.priceLarge),
                TextSpan(text: ' ${s.currency}', style: ed.t.label.copyWith(color: ed.c.ink3)),
              ])),
            ]),
          ),
          const SizedBox(height: 6),
          Text(s.payEachMeeting, style: ed.t.small.copyWith(color: ed.c.ink3)),
        ],
        if (past.isNotEmpty) section(s.pastReservations),
        for (final r in past.take(20)) line(r, Formatters.date(r.requestedAt ?? r.heldUntil), reservationOutcome(s, r.status, selling: false)),
      ]),
    );
  }
}
