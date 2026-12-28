import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/app_clock.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/listing_draft.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/notifications/presentation/controllers/notifications_controller.dart';
import '../../../features/profile/presentation/controllers/transactions_controller.dart';
import '../../../features/profile/presentation/screens/me_screen.dart' show MeTab;
import '../../../features/sell/presentation/controllers/sell_controller.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/status_label.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../onboarding/ed_identity_screens.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_products.dart';
import '../../widgets/ed_zoom.dart';
import '../../widgets/ed_text.dart';
import '../../../app/live_sync.dart';
import '../../../app/app_mode.dart';

/// Me: my name in oversized type, my listings fanned out like prints, my
/// numbers, two colour blocks (offers to answer, transactions), then my
/// listings by status and my drafts. Same data and actions as the original.
class EdMeScreen extends StatefulWidget {
  const EdMeScreen({super.key, this.initialTab = MeTab.active});
  final MeTab initialTab;

  @override
  State<EdMeScreen> createState() => _EdMeScreenState();
}

class _EdMeScreenState extends State<EdMeScreen> {
  late MeTab _tab = widget.initialTab;

  @override
  void didUpdateWidget(EdMeScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final me = context.watch<UserRepository>().me;
    final live = context.isLive;
    final repo = context.watch<ListingRepository>();
    final drafts = context.watch<SellController>().savedDrafts;
    final txCount = context.watch<TransactionsController>().count;
    final deals = context.watch<ConversationsController>();
    final offersToAnswer = deals.countFor(InboxTab.offers);
    final unread = context.select<NotificationsController, int>((n) => n.unreadCount);
    final wilaya = context.read<ReferenceRepository>().wilaya(me.wilayaId);
    final active = repo.bySeller(me.id, status: ListingStatus.active);
    final reserved = repo.bySeller(me.id, status: ListingStatus.reserved);
    final sold = repo.bySeller(me.id, status: ListingStatus.sold);
    final shown = switch (_tab) {
      MeTab.active => active,
      MeTab.reserved => reserved,
      MeTab.sold => sold,
      MeTab.drafts => const <Listing>[],
    };
    return EdScaffold(
      hasNav: true,
      onRefresh: context.read<LiveSync?>()?.refresh,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter - 6, 0),
            child: Row(children: [
              Expanded(child: EdLabel(s.myArchive, color: ed.c.ink3)),
              EdCircleButton(icon: AppIcons.bell, semanticLabel: s.notifications, badge: unread == 0 ? null : unread, onPressed: () => context.push(Routes.notifications)),
              const SizedBox(width: 4),
              EdCircleButton(icon: AppIcons.gear, semanticLabel: s.settingsTitle, onPressed: () => context.push(Routes.settings)),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: EdMegaLines(BidiText.nameLinesIn(context, me.name), style: ed.t.mega.copyWith(fontSize: 64), semanticsLabel: me.name)),
                const SizedBox(width: 10),
                Padding(padding: const EdgeInsets.only(bottom: 8), child: EdAvatarButton(asset: me.avatar, name: me.name, child: Avatar(asset: me.avatar, name: me.name, size: 72))),
              ]),
              const EdAccountNotice(),
              const SizedBox(height: EdSpace.md),
              Text(s.sinceYear(live ? context.loc(wilaya.name) : '${s.myDistrict}, ${context.loc(wilaya.name)}', me.memberSince), style: ed.t.small.copyWith(color: ed.c.ink3)),
              if (me.bio.isNotEmpty) ...[
                const SizedBox(height: EdSpace.md),
                ContentText(me.bio, style: ed.t.lead),
              ],
              if (live)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: EdLabelButton(label: s.editProfile, icon: AppIcons.edit, onTap: () => context.push(Routes.editProfile)),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: EdLabelButton(label: s.viewPublicProfile, trailingIcon: AppIcons.forward, underline: false, onTap: () => context.push(Routes.seller(me.id))),
              ),
            ]),
          ),
        ),
        if (active.isNotEmpty || reserved.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
              child: Pressable(
                onTap: () => context.push(Routes.seller(me.id)),
                semanticLabel: s.viewPublicProfile,
                scale: .985,
                child: ExcludeSemantics(child: EdFan(listings: [...active, ...reserved], height: 150)),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xl, EdSpace.gutter, 0),
            child: Row(children: [
              _Stat(value: '${me.handovers}', label: s.verifiedHandovers),
              _Stat(value: me.ratingText, label: '${me.reviewCount} ${s.reviews}'),
              if (live)
                _Stat(value: '${unitsSold(repo.bySeller(me.id))}', label: s.tabSold)
              else
                _Stat(value: me.replyRate == null ? '—' : '${me.replyRate}%', label: s.replyRate),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.xl, EdSpace.gutter, 0),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: _Block(
                    color: EdPalette.lilac,
                    ink: EdPalette.ink,
                    label: s.offersToAnswer,
                    value: '$offersToAnswer',
                    onTap: () => context.go('${Routes.inbox}?tab=offers'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Block(
                    color: ed.c.surface,
                    ink: ed.c.ink,
                    label: s.transactions,
                    value: '$txCount',
                    onTap: () => context.push(Routes.transactions),
                  ),
                ),
              ]),
            ),
          ),
        ),
        if (live)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter, 0),
              child: EdRow(
                leading: AppIcon(AppIcons.clock, size: 20, color: ed.c.ink),
                title: s.requestsRow,
                subtitle: s.requestsToAnswerCount(deals.requestsToAnswer),
                chevron: true,
                onTap: () => context.push(Routes.reservationRequests),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.xl)),
        SliverToBoxAdapter(
          child: EdChipRow(children: [
            EdChip(label: s.tabActive, count: active.length, selected: _tab == MeTab.active, onTap: () => setState(() => _tab = MeTab.active)),
            EdChip(label: s.tabReservedMine, count: reserved.length, selected: _tab == MeTab.reserved, onTap: () => setState(() => _tab = MeTab.reserved)),
            EdChip(label: s.tabSold, count: sold.length, selected: _tab == MeTab.sold, onTap: () => setState(() => _tab = MeTab.sold)),
            EdChip(label: s.tabDrafts, count: drafts.length, selected: _tab == MeTab.drafts, onTap: () => setState(() => _tab = MeTab.drafts)),
          ]),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.sm)),
        if (_tab == MeTab.drafts)
          drafts.isEmpty
              ? const SliverToBoxAdapter(child: _Empty())
              : SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
                  sliver: SliverList.builder(
                    itemCount: drafts.length + 1,
                    itemBuilder: (_, i) => i == 0
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(s.draftsHint, style: ed.t.small.copyWith(color: ed.c.ink3)),
                          )
                        : _DraftRow(draft: drafts[i - 1]),
                  ),
                )
        else if (shown.isEmpty)
          const SliverToBoxAdapter(child: _Empty())
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) => _MyLine(listing: shown[i], tab: _tab),
            ),
          ),
      ],
    );
  }
}

/// Units handed over: one listing can stand for several sales.
int unitsSold(Iterable<Listing> mine) => mine.fold(0, (n, l) => n + (l.stock?.sold ?? (l.isSold ? 1 : 0)));

class _MyLine extends StatelessWidget {
  const _MyLine({required this.listing, required this.tab});
  final Listing listing;
  final MeTab tab;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final l = listing;
    final detail = switch (tab) {
      MeTab.active when context.isLive && l.isMultiple => [
          s.unitsAvailable(l.available),
          if (l.stock!.reserved > 0) s.unitsReserved(l.stock!.reserved),
          if (l.stock!.sold > 0) s.unitsSold(l.stock!.sold),
        ].join(' · '),
      MeTab.active when context.isLive => l.savedCount == 0 ? null : s.savedBy(l.savedCount),
      MeTab.sold when context.isLive && l.isMultiple => '${s.soldOut} · ${s.unitsSold(l.stock!.sold)}',
      MeTab.sold when context.isLive => switch (context.watch<TransactionsController>().latestFor(l.id)) {
          final t? => s.recordNo(t.recordNo),
          null => null,
        },
      MeTab.active => s.viewsAndSaves(40 + l.catalogueNo % 60, l.catalogueNo % 9),
      MeTab.reserved => switch (context.read<ConversationsController>().holdEndFor(l.id)) {
          final end? => s.reservedHoursLeft(AppClock.hoursUntil(end)),
          null => s.statusReserved,
        },
      _ => s.handoverNo(l.catalogueNo + 200),
    };
    return EdLine(listing: l, detail: detail, onTap: () => context.push(Routes.product(l.id)));
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Expanded(
      child: Semantics(
        label: '$value $label',
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: ed.t.priceLarge.copyWith(fontSize: 38)),
          const SizedBox(height: 4),
          Text(ed.upper(label), style: ed.t.index.copyWith(fontSize: 9.5), maxLines: 2),
        ]),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.color, required this.ink, required this.label, required this.value, required this.onTap});
  final Color color;
  final Color ink;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Pressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: '$label: $value',
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(EdRadius.image)),
        child: ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(ed.upper(label), style: ed.t.label.copyWith(color: ink.withValues(alpha: .65), fontSize: 10))),
              AppIcon(AppIcons.arrowUpRight, size: 16, color: ink),
            ]),
            const SizedBox(height: 18),
            Text(value, style: ed.t.display.copyWith(color: ink, fontSize: 52)),
          ]),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return EdEmptyState(
      title: s.noListingsHere,
      body: s.noListingsBody,
      actions: [EdButton(label: s.sellSomething, height: 46, onPressed: () => context.go(Routes.sell))],
    );
  }
}

class _DraftRow extends StatelessWidget {
  const _DraftRow({required this.draft});
  final SavedDraft draft;

  Future<bool> _confirm(BuildContext context) {
    final s = context.stringsNow;
    return showConfirmSheet(context, title: s.deleteDraftTitle, message: s.deleteDraftBody, confirmLabel: s.deleteDraft, cancelLabel: s.cancel);
  }

  Future<void> _delete(BuildContext context) async {
    final (sell, s) = (context.read<SellController>(), context.stringsNow);
    if (!await _confirm(context)) return;
    sell.deleteDraft(draft.id);
    if (context.mounted) AppToast.show(context, s.draftDeleted, icon: AppIcons.trash);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final d = draft;
    final cat = context.read<ReferenceRepository>().category(d.categoryId);
    final icon = AppIcon(cat.icon, size: 24, color: ed.c.isDark ? ed.c.ink : EdPalette.ink);
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    final title = d.title.en == '—' ? s.untitledDraft : context.loc(d.title);
    return Dismissible(
      key: ValueKey('draft-${d.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(color: EdPalette.blush, borderRadius: BorderRadius.circular(EdRadius.small)),
        child: const AppIcon(AppIcons.trash, color: EdPalette.ink),
      ),
      confirmDismiss: (_) => _confirm(context),
      onDismissed: (_) {
        context.read<SellController>().deleteDraft(d.id);
        AppToast.show(context, s.draftDeleted, icon: AppIcons.trash);
      },
      child: Pressable(
        semanticLabel: '${s.tabDrafts}, $title',
        scale: .98,
        onTap: () {
          final sell = context.read<SellController>();
          if (d.uploadFailed) {
            sell.showFailedUpload(d, context.stringsNow.of(d.title));
            context.push(Routes.sellUpload);
          } else {
            sell.resumeDraft(d, title: context.stringsNow.of(d.title));
            context.push(Routes.sellForm);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ed.c.line))),
          child: Row(children: [
            Container(
              width: 64,
              height: 72,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: EdPalette.forCategory(d.categoryId).withValues(alpha: ed.c.isDark ? .3 : 1), borderRadius: BorderRadius.circular(16)),
              alignment: Alignment.center,
              child: switch (d.photos.firstOrNull) {
                final photo? => Image.file(File(photo.localPath), width: 64, height: 72, fit: BoxFit.cover, cacheWidth: 200, excludeFromSemantics: true, errorBuilder: (_, _, _) => icon),
                null => icon,
              },
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(ed.upper(context.loc(cat.label)), style: ed.t.index),
                const SizedBox(height: 3),
                ContentText(title, style: ed.t.lead.copyWith(fontSize: 16, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(d.uploadFailed ? (context.isLive ? s.uploadFailedRetry : s.uploadFailedRetrying) : [s.photosSaved(d.photoCount), if (d.units > 1) s.units(d.units)].join(' · '), style: muted),
                if (d.editedAt case final at?) Text(s.editedOn('${Formatters.dayMonth(at.toLocal())} · ${Formatters.clock(at.toLocal())}'), style: muted),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              StatusLabel(d.uploadFailed ? StatusKind.retry : StatusKind.draft),
              EdCircleButton(icon: AppIcons.trash, style: EdCircleStyle.plain, semanticLabel: '${s.deleteDraft}, $title', onPressed: () => _delete(context)),
            ]),
          ]),
        ),
      ),
    );
  }
}
