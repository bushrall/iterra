import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_gradients.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_shadows.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/models/listing_draft.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/star_rating.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/pressable.dart';
import '../../../../shared/widgets/navigation/segmented_tabs.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../notifications/presentation/controllers/notifications_controller.dart';
import '../../../sell/presentation/controllers/sell_controller.dart';
import '../controllers/transactions_controller.dart';

enum MeTab {
  active,
  reserved,
  sold,
  drafts;

  static MeTab fromName(String? name) => values.firstWhere((t) => t.name == name, orElse: () => active);
}

/// Seller dashboard: reputation up top, listings by status, drafts with
/// upload state.
class MeScreen extends StatefulWidget {
  const MeScreen({super.key, this.initialTab = MeTab.active});
  final MeTab initialTab;

  @override
  State<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends State<MeScreen> {
  late MeTab _tab = widget.initialTab;

  @override
  void didUpdateWidget(MeScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final me = context.read<UserRepository>().me;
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
    return AppScaffold(
      hasDock: true,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverPad(
          top: AppSpacing.md,
          horizontal: 20,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(s.myArchive, style: t.meta)),
              AppIconButton(icon: AppIcons.bell, semanticLabel: s.notifications, badge: unread == 0 ? null : unread, onPressed: () => context.push(Routes.notifications)),
              const SizedBox(width: AppSpacing.sm),
              AppIconButton(icon: AppIcons.gear, semanticLabel: s.settingsTitle, onPressed: () => context.push(Routes.settings)),
            ]),
            const SizedBox(height: AppSpacing.xxl),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Avatar(asset: me.avatar, name: me.name, size: 92)),
              const SizedBox(width: 22),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(header: true, child: Text(me.name, style: t.display2)),
                  const SizedBox(height: 4),
                  Text(s.sinceYear('${s.myDistrict}, ${context.loc(wilaya.name)}', me.memberSince), style: t.caption),
                  const SizedBox(height: 4),
                  AppLinkButton(label: s.viewPublicProfile, onPressed: () => context.push(Routes.seller(me.id))),
                ]),
              ),
            ]),
            const SizedBox(height: AppSpacing.xxl),
            StatGrid(items: [
              ('${me.handovers}', Text(s.verifiedHandovers)),
              (me.rating.toStringAsFixed(1), Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [StarRating(rating: me.rating, size: 10), Text(' ${me.reviewCount} ${s.reviews}')])),
              (me.replyRate == null ? '—' : '${me.replyRate}%', Text(s.replyRate)),
            ]),
            const SizedBox(height: AppSpacing.lg),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: Pressable(
                    semanticLabel: '${s.offersToAnswer}: $offersToAnswer',
                    onTap: () => context.go('${Routes.inbox}?tab=offers'),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(gradient: AppGradients.plum, borderRadius: BorderRadius.circular(AppRadius.panel), boxShadow: AppShadows.promo),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.offersToAnswer, style: t.meta.copyWith(color: AppPalette.signal)),
                        const SizedBox(height: 4),
                        NumText('$offersToAnswer', style: t.display2.copyWith(color: c.onPrimary)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Pressable(
                    semanticLabel: '${s.transactions}: $txCount',
                    onTap: () => context.push(Routes.transactions),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(AppRadius.panel)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.transactions, style: t.meta),
                        const SizedBox(height: 4),
                        NumText('$txCount', style: t.display2),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.lg),
            child: SegmentedTabs<MeTab>(
              selected: _tab,
              onChanged: (v) => setState(() => _tab = v),
              tabs: [
                SegmentTab(MeTab.active, s.tabActive, count: active.length),
                SegmentTab(MeTab.reserved, s.tabReservedMine, count: reserved.length),
                SegmentTab(MeTab.sold, s.tabSold, count: sold.length),
                SegmentTab(MeTab.drafts, s.tabDrafts, count: drafts.length),
              ],
            ),
          ),
        ),
        if (_tab == MeTab.drafts)
          drafts.isEmpty
              ? SliverToBoxAdapter(child: _Empty())
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
                  sliver: SliverList.builder(itemCount: drafts.length, itemBuilder: (_, i) => _DraftRow(draft: drafts[i])),
                )
        else if (shown.isEmpty)
          SliverToBoxAdapter(child: _Empty())
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
            sliver: SliverList.builder(
              itemCount: shown.length,
              itemBuilder: (_, i) {
                final l = shown[i];
                final detail = switch (_tab) {
                  MeTab.active => s.viewsAndSaves(40 + l.catalogueNo % 60, l.catalogueNo % 9),
                  MeTab.reserved => switch (deals.holdEndFor(l.id)) {
                    final end? => s.reservedHoursLeft(AppClock.hoursUntil(end)),
                    null => s.statusReserved,
                  },
                  _ => s.handoverNo(l.catalogueNo + 200),
                };
                return CatalogueLine(
                  listing: l,
                  showDistance: false,
                  detail: Text(detail, style: t.caption),
                  onTap: () => context.push(Routes.product(l.id)),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return StateView(
      icon: AppIcons.box,
      title: s.noListingsHere,
      body: s.noListingsBody,
      actions: [AppButton.primary(label: s.sellSomething, size: AppButtonSize.small, onPressed: () => context.go(Routes.sell))],
    );
  }
}

class _DraftRow extends StatelessWidget {
  const _DraftRow({required this.draft});
  final SavedDraft draft;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final d = draft;
    return Dismissible(
      key: ValueKey('draft-${d.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: c.errorBg,
        child: AppIcon(AppIcons.trash, color: c.error),
      ),
      onDismissed: (_) {
        context.read<SellController>().deleteDraft(d.id);
        AppToast.show(context, s.draftDeleted, icon: AppIcons.trash);
      },
      child: Pressable(
        semanticLabel: context.loc(d.title),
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
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(children: [
            Container(
              width: 64,
              height: 64,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: c.line3)),
              child: ItemPlate(categoryId: d.categoryId, borderRadius: BorderRadius.circular(13), iconScale: .4),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.loc(d.title), style: t.small.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(d.uploadFailed ? s.uploadFailedRetrying : s.photosSaved(d.photoCount), style: t.caption),
              ]),
            ),
            StatusLabel(d.uploadFailed ? StatusKind.retry : StatusKind.draft),
          ]),
        ),
      ),
    );
  }
}
