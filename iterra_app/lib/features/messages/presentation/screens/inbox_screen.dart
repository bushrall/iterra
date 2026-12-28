import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/feedback/offline_strip.dart';
import '../../../../shared/widgets/feedback/state_view.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/layout/pressable.dart';
import '../../../../shared/widgets/navigation/segmented_tabs.dart';
import '../../../../shared/widgets/inputs/search_pill.dart';
import '../controllers/conversations_controller.dart';

/// Inbox: every thread shows its object and where the deal stands.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key, this.initialTab = InboxTab.buying});
  final InboxTab initialTab;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  late InboxTab _tab = widget.initialTab;
  final _query = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(InboxScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final deals = context.watch<ConversationsController>();
    final users = context.read<UserRepository>();
    final listings = context.read<ListingRepository>();
    final q = _query.text.trim().toLowerCase();
    final rows = deals.inbox(_tab).where((c) {
      if (q.isEmpty) return true;
      return users.byId(c.userId).name.toLowerCase().contains(q) || listings.byId(c.listingId).title.matches(q);
    }).toList();
    return AppScaffold(
      hasDock: true,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverPad(
          top: AppSpacing.md,
          child: Row(children: [
            Expanded(child: Semantics(header: true, child: Text(s.messagesTitle, style: t.display1.copyWith(fontSize: 30)))),
            AppIconButton(
              icon: _searching ? AppIcons.close : AppIcons.search,
              semanticLabel: _searching ? s.close : s.searchMessages,
              onPressed: () => setState(() {
                _searching = !_searching;
                if (!_searching) _query.clear();
              }),
            ),
          ]),
        ),
        if (_searching)
          SliverPad(
            top: AppSpacing.md,
            child: SearchPill(placeholder: s.searchMessages, controller: _query, autofocus: true, height: 46, onChanged: (_) => setState(() {})),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: SegmentedTabs<InboxTab>(
              selected: _tab,
              onChanged: (v) => setState(() => _tab = v),
              tabs: [
                SegmentTab(InboxTab.buying, s.tabBuying, count: deals.countFor(InboxTab.buying)),
                SegmentTab(InboxTab.selling, s.tabSelling, count: deals.countFor(InboxTab.selling)),
                SegmentTab(InboxTab.offers, s.tabOffers, count: deals.countFor(InboxTab.offers)),
              ],
            ),
          ),
        ),
        if (rows.isEmpty)
          SliverToBoxAdapter(
            child: StateView(
              icon: AppIcons.chat,
              title: s.noConversations,
              body: s.noConversationsBody,
              actions: [AppButton.primary(label: s.exploreItems, size: AppButtonSize.small, onPressed: () => context.go(Routes.home))],
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            sliver: SliverList.builder(itemCount: rows.length, itemBuilder: (_, i) => _ThreadRow(conversation: rows[i])),
          ),
      ],
    );
  }
}

class _ThreadRow extends StatelessWidget {
  const _ThreadRow({required this.conversation});
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final conv = conversation;
    final u = context.read<UserRepository>().byId(conv.userId);
    final l = context.read<ListingRepository>().byId(conv.listingId);
    final unread = conv.unread > 0;
    final kind = switch (conv.state) {
      DealState.active => StatusKind.active,
      DealState.offer => StatusKind.offer,
      DealState.countered => StatusKind.countered,
      DealState.requested => StatusKind.requested,
      DealState.reserved => StatusKind.reserved,
      DealState.expired => StatusKind.expired,
      DealState.blocked => StatusKind.blocked,
      DealState.completed => StatusKind.sold,
    };
    return Pressable(
      semanticLabel: '${u.name}, ${context.loc(l.title)}, ${context.loc(conv.lastMessage)}${unread ? ', ${s.unreadCount(conv.unread)}' : ''}',
      onTap: () => context.push(Routes.conversation(conv.id)),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 56,
            height: 60,
            child: Stack(clipBehavior: Clip.none, children: [
              SizedBox(width: 56, child: ItemPlate.listing(l, aspectRatio: 1, borderRadius: BorderRadius.circular(14), iconScale: .4)),
              PositionedDirectional(bottom: 0, end: -6, child: Avatar(asset: u.avatar, name: u.name, size: 24, ring: c.background)),
            ]),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(u.name, style: t.small.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600)),
                Expanded(child: Text(' · ${context.loc(l.title)}', style: t.caption, maxLines: 1, overflow: TextOverflow.ellipsis)),
                NumText(conv.time, style: t.caption),
              ]),
              const SizedBox(height: 4),
              Text(
                context.loc(conv.lastMessage),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.small.copyWith(color: unread ? c.textPrimary : null, fontWeight: unread ? FontWeight.w500 : null),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(children: [
                StatusLabel(kind),
                const Spacer(),
                if (unread) TagLabel(text: '${conv.unread}', tone: LabelTone.solid, numeric: true),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
