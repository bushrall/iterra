import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/notifications/phone_notifications.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/notification_item.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/handover/presentation/controllers/handover_controller.dart';
import '../../../features/notifications/presentation/controllers/notifications_controller.dart';
import '../../../features/notifications/presentation/screens/notifications_screen.dart' show NotificationsScreen, openNotification;
import '../../../features/profile/presentation/controllers/transactions_controller.dart';
import '../../../features/settings/presentation/controllers/app_settings_controller.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_phone_permission.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_stock.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// The ledger: every verified handover as a numbered line, with totals and
/// a way to rate the ones not rated yet.
class EdTransactionsScreen extends StatelessWidget {
  const EdTransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final tx = context.watch<TransactionsController>();
    final listings = context.read<ListingRepository>();
    final users = context.watch<UserRepository>();
    final sold = tx.all.where((r) => r.sold).fold(0, (a, r) => a + r.amount);
    final bought = tx.all.where((r) => !r.sold).fold(0, (a, r) => a + r.amount);
    return EdPage(
      kicker: s.edRecords(tx.count),
      headline: s.transactions,
      children: [
        Row(children: [
          Expanded(child: _Total(label: s.edEarned, value: sold == 0 ? '0' : Formatters.ltr('+${Formatters.amount(sold)}'), color: EdPalette.lilac)),
          const SizedBox(width: 10),
          Expanded(child: _Total(label: s.edSpent, value: bought == 0 ? '0' : Formatters.ltr('−${Formatters.amount(bought)}'), color: ed.c.surface)),
        ]),
        const SizedBox(height: EdSpace.xl),
        for (final r in tx.all)
          Builder(builder: (context) {
            final l = listings.byId(r.listingId);
            final who = users.byId(r.counterpartId);
            final amount = Formatters.ltr('${r.sold ? '+' : '−'}${Formatters.amount(r.amount)}');
            return Pressable(
              onTap: () => context.push(Routes.product(l.id)),
              semanticLabel: '${Formatters.catalogue(r.recordNo)}, ${edUnitsOf(context, context.loc(l.title), r.quantity, r.variant)}, ${r.sold ? s.soldTo : s.boughtFrom} ${who.name}, $amount ${s.currency}',
              scale: .99,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
                child: Row(children: [
                  SizedBox(width: 44, child: Text(context.isLive ? '${r.recordNo}' : '0${r.recordNo}', style: ed.t.index)),
                  SizedBox(width: 48, height: 58, child: EdPhoto(listing: l, radius: 12, showStatus: false)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      ContentText(edUnitsOf(context, context.loc(l.title), r.quantity, r.variant), style: ed.t.body.copyWith(color: ed.c.ink, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 2),
                      Row(children: [
                        Avatar(asset: who.avatar, name: who.name, size: 16),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text('${r.sold ? s.soldTo : s.boughtFrom} ${who.name} · ${r.date}',
                              style: ed.t.small.copyWith(color: ed.c.ink3, fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ]),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(amount, style: ed.t.price.copyWith(color: r.sold ? ed.c.ink : ed.c.ink2)),
                    if (r.rated)
                      Padding(padding: const EdgeInsets.only(top: 6), child: EdLabel(s.rated, color: ed.c.ink3))
                    else
                      EdLabelButton(
                        label: s.rateAction,
                        underline: true,
                        onTap: () {
                          context.read<HandoverController>().startReview(r);
                          context.push(Routes.review);
                        },
                      ),
                  ]),
                ]),
              ),
            );
          }),
        if (tx.all.isEmpty) Padding(padding: const EdgeInsets.only(bottom: EdSpace.lg), child: Text(s.noTransactions, style: ed.t.body)),
        if (tx.notListed > 0) Container(
          padding: const EdgeInsets.only(top: EdSpace.lg),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: ed.c.line))),
          child: Text(s.olderRecords(tx.notListed), style: ed.t.small.copyWith(color: ed.c.ink3), textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final pastel = color != ed.c.surface;
    final bg = pastel && ed.c.isDark ? color.withValues(alpha: .22) : color;
    final fg = pastel && !ed.c.isDark ? EdPalette.ink : ed.c.ink;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(EdRadius.image), border: pastel ? null : Border.all(color: ed.c.line)),
      child: Semantics(
        label: '$label $value ${context.strings.currency}',
        excludeSemantics: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(ed.upper(label), style: ed.t.label.copyWith(color: fg.withValues(alpha: .65))),
          const SizedBox(height: 10),
          FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(value, style: ed.t.priceLarge.copyWith(color: fg))),
          Text(context.strings.currency, style: ed.t.index.copyWith(color: fg.withValues(alpha: .6))),
        ]),
      ),
    );
  }
}

/// The notification centre: filter by kind, grouped by day, tap to open.
class EdNotificationsScreen extends StatelessWidget {
  const EdNotificationsScreen({super.key});

  static const _filters = <NotificationKind?>[null, NotificationKind.offer, NotificationKind.match, NotificationKind.reservation, NotificationKind.drop, NotificationKind.handover, NotificationKind.account];

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final n = context.watch<NotificationsController>();
    final settings = context.watch<AppSettingsController>();
    final groups = [
      (s.groupToday, n.inGroup(NotificationGroup.today)),
      (s.groupThisWeek, n.inGroup(NotificationGroup.thisWeek)),
      (s.groupEarlier, n.inGroup(NotificationGroup.earlier)),
    ];
    final empty = groups.every((g) => g.$2.isEmpty);
    return EdScaffold(
      onRefresh: context.isLive ? n.refresh : null,
      slivers: [
        SliverToBoxAdapter(
          child: EdTopBar(
            leading: const EdBackButton(),
            trailing: [
              EdLabelButton(
                label: s.markAllRead,
                color: n.unreadCount == 0 ? ed.c.ghost : ed.c.ink,
                onTap: n.unreadCount == 0
                    ? null
                    : () {
                        n.markAllRead();
                        AppToast.show(context, s.allMarkedRead, icon: AppIcons.check);
                      },
              ),
            ],
          ),
        ),
        SliverToBoxAdapter(child: EdPageHeader(kicker: s.edUnread(n.unreadCount), headline: s.notifications)),
        if (context.isLive ? context.watch<PhoneNotifications>().permission == PhonePermission.denied || context.watch<PhoneNotifications>().permission == PhonePermission.notAsked : !settings.notificationsAllowed)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, 0, EdSpace.gutter, EdSpace.lg),
              child: context.isLive
                  ? const EdPhonePermission()
                  : EdNotice(
                      tone: EdTone.warning,
                      icon: AppIcons.bell,
                      title: s.notifOffTitle,
                      body: s.notifOffBody,
                      actions: [
                        EdLabelButton(
                          label: s.turnOn,
                          underline: true,
                          color: ed.c.isDark ? ed.c.ink : EdPalette.ink,
                          onTap: () => settings.setNotificationsAllowed(true),
                        ),
                      ],
                    ),
            ),
          ),
        SliverToBoxAdapter(
          child: EdChipRow(children: [
            for (final k in _filters)
              // Search matches are not sent by the backend.
              if (context.isLive ? k != NotificationKind.match : k != NotificationKind.reservation && k != NotificationKind.account)
              EdChip(label: k == null ? s.all : NotificationsScreen.kindLabel(s, k), selected: n.filter == k, onTap: () => n.setFilter(k)),
          ]),
        ),
        if (empty)
          SliverToBoxAdapter(
            child: EdEmptyState(
              kicker: s.notifEmptyMeta,
              title: s.notifEmptyTitle,
              body: n.filter == null && context.isLive ? s.notifNoneYet : s.notifEmptyBody,
              actions: [if (n.filter != null || !context.isLive) EdButton(label: s.showAll, height: 46, style: EdButtonStyle.outline, onPressed: () => n.setFilter(null))],
            ),
          )
        else
          for (final (label, items) in groups)
            if (items.isNotEmpty) ...[
              SliverToBoxAdapter(child: EdIndexHeader(index: '${items.length}'.padLeft(2, '0'), title: label)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
                sliver: SliverList.list(children: [for (final item in items) _NotificationLine(item: item)]),
              ),
            ],
      ],
    );
  }
}

class _NotificationLine extends StatelessWidget {
  const _NotificationLine({required this.item});
  final NotificationItem item;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final listing = context.read<ListingRepository>().byId(item.listingId);
    final kind = NotificationsScreen.kindLabel(s, item.kind);
    final title = context.loc(item.title);
    final subtitle = context.loc(item.subtitle);
    final tint = switch (item.kind) {
      NotificationKind.offer => EdPalette.lilac,
      NotificationKind.match => EdPalette.powder,
      NotificationKind.drop => EdPalette.butter,
      NotificationKind.reservation => EdPalette.blush,
      NotificationKind.handover => EdPalette.stone,
      NotificationKind.account => EdPalette.stone,
    };
    return Pressable(
      onTap: () => openNotification(context, item),
      semanticLabel: '$kind. $title. $subtitle. ${item.time}${item.unread ? '. ${s.unreadLabel}' : ''}',
      scale: .99,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: ed.c.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 54,
              height: 64,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: EdPhoto(listing: listing, radius: 14, showStatus: false)),
                PositionedDirectional(
                  bottom: -5,
                  end: -5,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(color: tint, shape: BoxShape.circle, border: Border.all(color: ed.c.ground, width: 2)),
                    alignment: Alignment.center,
                    child: AppIcon(item.icon, size: 11, color: EdPalette.ink),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: EdLabel(kind, color: ed.c.ink3)),
                  Text(item.time, style: ed.t.index),
                ]),
                const SizedBox(height: 4),
                Text(title, style: ed.t.body.copyWith(color: ed.c.ink, fontWeight: item.unread ? FontWeight.w600 : FontWeight.w400)),
                Text(subtitle, style: ed.t.small.copyWith(color: ed.c.ink3)),
              ]),
            ),
            if (item.unread) ...[
              const SizedBox(width: 10),
              Container(margin: const EdgeInsets.only(top: 6), width: 8, height: 8, decoration: const BoxDecoration(color: EdPalette.blush, shape: BoxShape.circle)),
            ],
          ]),
        ),
      ),
    );
  }
}
