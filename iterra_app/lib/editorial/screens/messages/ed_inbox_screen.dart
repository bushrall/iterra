import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/models/conversation.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../shared/widgets/feedback/offline_strip.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/status_label.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_deals.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// Messages: an oversized title, tabs as chips, conversations as rows with
/// the item photograph and the other person's portrait overlapping. Same
/// controller, tabs, search and states as the original inbox.
class EdInboxScreen extends StatefulWidget {
  const EdInboxScreen({super.key, this.initialTab = InboxTab.buying});
  final InboxTab initialTab;

  @override
  State<EdInboxScreen> createState() => _EdInboxScreenState();
}

class _EdInboxScreenState extends State<EdInboxScreen> {
  InboxTab _tab = InboxTab.buying;

  /// Null until somebody picks a tab.
  InboxTab? _picked;
  final _query = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(EdInboxScreen old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final deals = context.watch<ConversationsController>();
    final users = context.watch<UserRepository>();
    final listings = context.watch<ListingRepository>();
    // Someone who only sells should not land on an empty "Buying".
    final onlySells = context.isLive && deals.countFor(InboxTab.buying) == 0 && deals.countFor(InboxTab.selling) > 0;
    _tab = _picked ?? (widget.initialTab == InboxTab.buying && onlySells ? InboxTab.selling : widget.initialTab);
    final q = _query.text.trim().toLowerCase();
    final rows = deals.inbox(_tab).where((c) {
      if (q.isEmpty) return true;
      return users.byId(c.userId).name.toLowerCase().contains(q) || listings.byId(c.listingId).title.matches(q) || c.lastMessage.matches(q);
    }).toList();
    return EdScaffold(
      hasNav: true,
      onRefresh: context.isLive ? deals.refreshInbox : null,
      slivers: [
        const SliverToBoxAdapter(child: OfflineStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.sm, EdSpace.gutter - 6, 0),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Padding(padding: const EdgeInsets.only(top: 8), child: EdLabel(s.unreadCount(deals.unreadTotal), color: ed.c.ink3))),
              EdCircleButton(
                icon: _searching ? AppIcons.close : AppIcons.search,
                semanticLabel: _searching ? s.close : s.searchMessages,
                onPressed: () => setState(() {
                  _searching = !_searching;
                  if (!_searching) _query.clear();
                }),
              ),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            child: EdMegaLines(s.messagesTitle.toLowerCase(), style: ed.t.mega),
          ),
        ),
        if (_searching)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
              child: TextField(
                controller: _query,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: ed.t.title,
                cursorColor: ed.c.ink,
                decoration: InputDecoration(
                  hintText: s.searchMessages,
                  hintStyle: ed.t.title.copyWith(color: ed.c.ghost),
                  border: UnderlineInputBorder(borderSide: BorderSide(color: ed.c.line)),
                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: ed.c.ink)),
                ),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.lg)),
        SliverToBoxAdapter(
          child: EdChipRow(children: [
            EdChip(label: s.tabBuying, count: deals.countFor(InboxTab.buying), selected: _tab == InboxTab.buying, onTap: () => setState(() => _picked = InboxTab.buying)),
            EdChip(label: s.tabSelling, count: deals.countFor(InboxTab.selling), selected: _tab == InboxTab.selling, onTap: () => setState(() => _picked = InboxTab.selling)),
            EdChip(label: s.tabOffers, count: deals.countFor(InboxTab.offers), selected: _tab == InboxTab.offers, onTap: () => setState(() => _picked = InboxTab.offers)),
            EdChip(label: s.tabFlagged, icon: AppIcons.star, count: deals.countFor(InboxTab.flagged), selected: _tab == InboxTab.flagged, onTap: () => setState(() => _picked = InboxTab.flagged)),
          ]),
        ),
        if (deals.requestsToAnswer > 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
              child: EdNotice(
                tone: EdTone.warning,
                icon: AppIcons.clock,
                title: s.requestsRow,
                body: s.requestsToAnswerCount(deals.requestsToAnswer),
                onTap: () => context.push(Routes.reservationRequests),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: EdSpace.md)),
        if (deals.inboxLoading)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(EdSpace.xxl),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
            ),
          )
        else if (deals.inboxFailed)
          SliverToBoxAdapter(
            child: EdEmptyState(
              title: s.inboxFailed,
              body: s.listingsUnavailableNetwork,
              actions: [EdButton(label: s.tryAgain, height: 46, onPressed: deals.refreshInbox)],
            ),
          )
        else if (rows.isEmpty && q.isNotEmpty)
          SliverToBoxAdapter(child: EdEmptyState(title: s.noConversationFound, body: s.noConversationFoundBody))
        else if (rows.isEmpty && _tab == InboxTab.flagged)
          SliverToBoxAdapter(child: EdEmptyState(title: s.noStarred, body: s.noStarredBody))
        else if (rows.isEmpty)
          SliverToBoxAdapter(
            child: EdEmptyState(
              title: s.noConversations,
              body: s.noConversationsBody,
              actions: [EdButton(label: s.exploreItems, height: 46, onPressed: () => context.go(Routes.home))],
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
            sliver: SliverList.builder(itemCount: rows.length, itemBuilder: (_, i) => _Thread(key: ValueKey(rows[i].id), conversation: rows[i])),
          ),
      ],
    );
  }
}

class _Thread extends StatelessWidget {
  const _Thread({super.key, required this.conversation});
  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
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
      semanticLabel: [
        if (conv.pinned) s.pinnedLabel,
        if (conv.flagged) s.starredLabel,
        u.name,
        context.loc(l.title),
        context.loc(conv.lastMessage),
        if (unread) s.unreadCount(conv.unread),
      ].join(', '),
      onTap: () => context.push(Routes.conversation(conv.id)),
      onLongPress: () => showConversationActions(context, conv.id),
      scale: .98,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 16, horizontal: conv.pinned ? 12 : 0),
        margin: conv.pinned ? const EdgeInsets.only(bottom: 6) : null,
        // A pinned conversation stands on its own sheet of paper.
        decoration: conv.pinned
            ? BoxDecoration(color: ed.c.surface, borderRadius: BorderRadius.circular(EdRadius.image))
            : BoxDecoration(border: Border(bottom: BorderSide(color: ed.c.line))),
        child: ExcludeSemantics(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 76,
              height: 80,
              child: Stack(clipBehavior: Clip.none, children: [
                SizedBox(width: 68, height: 76, child: EdPhoto(listing: l, radius: 18, showStatus: false)),
                PositionedDirectional(bottom: -4, end: -2, child: Avatar(asset: u.avatar, name: u.name, size: 30, ring: ed.c.ground)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(BidiText.isolateIn(context, u.name), style: ed.t.title.copyWith(fontSize: 19), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (conv.flagged || conv.pinned) const SizedBox(width: 6),
                  if (conv.flagged) ...[AppIcon(AppIcons.starFilled, size: 13, color: ed.c.ink), const SizedBox(width: 6)],
                  if (conv.pinned) ...[AppIcon(AppIcons.thumbtack, size: 13, color: ed.c.ink), const SizedBox(width: 6)],
                  Text(conv.time, style: ed.t.index),
                ]),
                const SizedBox(height: 2),
                ContentText(ed.upper(context.loc(l.title)), style: ed.t.index.copyWith(color: ed.c.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                ContentText(
                  context.loc(conv.lastMessage),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ed.t.small.copyWith(color: unread ? ed.c.ink : ed.c.ink2, fontWeight: unread ? FontWeight.w500 : null),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  StatusLabel(kind),
                  const Spacer(),
                  if (unread)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: EdPalette.blush, borderRadius: BorderRadius.circular(EdRadius.pill)),
                      child: Text('${conv.unread}', style: ed.t.index.copyWith(color: EdPalette.ink)),
                    ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
