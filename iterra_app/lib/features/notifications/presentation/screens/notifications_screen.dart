import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../editorial/screens/settings/ed_settings_screens.dart' show showEdReportsSheet;
import '../../../../data/models/notification_item.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_link_button.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/pressable.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../handover/presentation/controllers/handover_controller.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';
import '../../../profile/presentation/controllers/transactions_controller.dart';
import '../../../search/presentation/controllers/listing_search_controller.dart';
import '../../../settings/presentation/controllers/app_settings_controller.dart';
import '../controllers/notifications_controller.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../app/app_mode.dart';

/// Notification centre: grouped by day, filterable by kind, each type with
/// its own mark. Tapping a row marks it read and opens what it is about.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  static const _filters = <NotificationKind?>[null, NotificationKind.offer, NotificationKind.match, NotificationKind.drop, NotificationKind.handover];

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final n = context.watch<NotificationsController>();
    final settings = context.watch<AppSettingsController>();
    final groups = [
      (s.groupToday, n.inGroup(NotificationGroup.today)),
      (s.groupThisWeek, n.inGroup(NotificationGroup.thisWeek)),
    ];
    final empty = groups.every((g) => g.$2.isEmpty);
    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(
          title: s.notifications,
          actions: [
            AppButton.text(
              label: s.markAllRead,
              onPressed: n.unreadCount == 0
                  ? null
                  : () {
                      n.markAllRead();
                      AppToast.show(context, s.allMarkedRead, icon: AppIcons.check);
                    },
            ),
          ],
        ),
        if (!settings.notificationsAllowed)
          SliverPad(
            top: AppSpacing.sm,
            child: AppBanner(
              icon: AppIcons.bell,
              tone: BannerTone.warning,
              title: s.notifOffTitle,
              body: s.notifOffBody,
              actions: [AppLinkButton(label: s.turnOn, color: context.colors.error, showChevron: false, onPressed: () => settings.setNotificationsAllowed(true))],
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: ChipScroller(children: [
              for (final k in _filters)
                AppChip(label: k == null ? s.all : kindLabel(s, k), selected: n.filter == k, onTap: () => n.setFilter(k)),
            ]),
          ),
        ),
        if (empty)
          SliverToBoxAdapter(
            child: StateView(
              meta: s.notifEmptyMeta,
              icon: AppIcons.bell,
              title: s.notifEmptyTitle,
              body: s.notifEmptyBody,
              actions: [AppButton.secondary(label: s.showAll, size: AppButtonSize.small, onPressed: () => n.setFilter(null))],
            ),
          )
        else
          for (final (label, items) in groups)
            if (items.isNotEmpty) ...[
              SliverPad(top: AppSpacing.xl, child: Semantics(header: true, child: Text(label.toUpperCase(), style: t.meta))),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                sliver: SliverList.list(children: [for (final item in items) _NotificationRow(item: item)]),
              ),
            ],
      ],
    );
  }

  static String kindLabel(AppStrings s, NotificationKind k) => switch (k) {
        NotificationKind.offer => s.kindOffer,
        NotificationKind.match => s.kindMatch,
        NotificationKind.drop => s.kindDrop,
        NotificationKind.reservation => s.kindReservation,
        NotificationKind.handover => s.kindHandover,
        NotificationKind.account => s.chAccount,
      };
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({required this.item});

  final NotificationItem item;

  void _open(BuildContext context) => openNotification(context, item);

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final listing = context.read<ListingRepository>().byId(item.listingId);
    final accent = item.kind == NotificationKind.offer || item.kind == NotificationKind.handover;
    final kind = NotificationsScreen.kindLabel(s, item.kind);
    final title = context.loc(item.title);
    final subtitle = context.loc(item.subtitle);
    return Semantics(
      button: true,
      label: '$kind. $title. $subtitle. ${item.time}${item.unread ? '. ${s.unreadLabel}' : ''}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () => _open(context),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 48,
              height: 48,
              child: Stack(clipBehavior: Clip.none, children: [
                ItemPlate.listing(listing, aspectRatio: 1, borderRadius: BorderRadius.circular(12), iconScale: .4, showNumber: false),
                PositionedDirectional(
                  bottom: -6,
                  end: -6,
                  child: Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent ? c.offerBg : c.primary,
                      border: Border.all(color: c.background, width: 2),
                    ),
                    child: AppIcon(item.icon, size: 12, color: accent ? c.offer : c.onPrimary),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(kind.toUpperCase(), style: t.meta)),
                  NumText(item.time, style: t.caption.copyWith(color: c.textTertiary), weight: FontWeight.w500),
                ]),
                const SizedBox(height: 4),
                Text(title, style: t.small.copyWith(color: c.textPrimary, fontWeight: item.unread ? FontWeight.w600 : FontWeight.w400)),
                Text(subtitle, style: t.caption),
              ]),
            ),
            if (item.unread) ...[
              const SizedBox(width: 10),
              Padding(padding: const EdgeInsets.only(top: 6), child: SizedBox(width: 7, height: 7, child: ColoredBox(color: c.textPrimary))),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Marks [item] read and opens what it is about (both designs).
void openNotification(BuildContext context, NotificationItem item) {
  context.read<NotificationsController>().markRead(item.id);
  final listings = context.read<ListingRepository>();
  switch (item.target) {
    case NotificationTarget.conversation:
      final id = item.conversationId ?? (context.isLive ? null : 'c1');
      if (id != null) context.push(Routes.conversation(id));
    case NotificationTarget.results:
      context.read<ListingSearchController>().browseCategory(listings.byId(item.listingId).categoryId);
      context.push(Routes.results);
    case NotificationTarget.product:
      context.push(Routes.product(item.listingId));
    case NotificationTarget.reservation:
      context.push(Routes.reservation(item.listingId));
    case NotificationTarget.reports:
      showEdReportsSheet(context);
    case NotificationTarget.decisions:
      context.push(Routes.decisions);
    case NotificationTarget.appeals:
      context.push(Routes.moderationAppeals);
    case NotificationTarget.settings:
      context.push(Routes.settings);
    case NotificationTarget.profile:
      context.push(Routes.seller(UserRepository.meId));
    case NotificationTarget.review:
      final record = context.read<TransactionsController>().latestFor(item.listingId, withPerson: _counterpart(context, item));
      final handover = context.read<HandoverController>();
      record == null ? handover.start(item.listingId) : handover.startReview(record);
      context.push(Routes.review);
  }
}

/// The other person of the conversation a notification is about, when known.
String? _counterpart(BuildContext context, NotificationItem item) {
  final id = item.conversationId;
  final deals = context.read<ConversationsController>();
  return id != null && deals.exists(id) ? deals.conversation(id).userId : null;
}
