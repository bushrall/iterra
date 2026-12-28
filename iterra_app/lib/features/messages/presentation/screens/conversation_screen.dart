import 'dart:ui';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/feedback/not_found_view.dart';
import '../../../../shared/widgets/buttons/app_icon_button.dart';
import '../../../../shared/widgets/cards/listing_cards.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/indicators/avatar.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/star_rating.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/inputs/app_chip.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../handover/presentation/controllers/handover_controller.dart';
import '../../../product/presentation/widgets/offer_sheet.dart';
import '../../../product/presentation/widgets/person_actions_sheet.dart';
import '../../domain/chat_texts.dart';
import '../controllers/conversations_controller.dart';
import '../widgets/chat_documents.dart';
import '../widgets/deal_sheets.dart';

/// A conversation on the night surface. Offers are documents with a number,
/// a status and a deadline; quick actions follow where the deal stands.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key, required this.conversationId});
  final String conversationId;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ConversationsController>().markRead(widget.conversationId);
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final reduce = MediaQuery.of(context).disableAnimations;
      final end = _scroll.position.maxScrollExtent;
      reduce ? _scroll.jumpTo(end) : _scroll.animateTo(end, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    });
  }

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    context.read<ConversationsController>().sendText(widget.conversationId, text);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final ch = ChatColors.of(context);
    final deals = context.watch<ConversationsController>();
    if (!deals.exists(widget.conversationId)) return NotFoundView(message: context.strings.notAvailable);
    final conv = deals.conversation(widget.conversationId);
    final id = conv.id;
    final ms = deals.messages(id);
    if (ms.length != _lastCount) {
      _lastCount = ms.length;
      _scrollToEnd();
    }
    final u = context.read<UserRepository>().byId(conv.userId);
    final l = context.watch<ListingRepository>().byId(conv.listingId);
    final blocked = conv.state == DealState.blocked || deals.isBlocked(conv.userId);
    final stage = deals.stageOf(id);
    final reserved = deals.hasReservation(id);
    final meetOk = deals.meetingAgreed(id);
    final buying = conv.role == ConversationRole.buying;
    final closed = deals.isClosed(id);

    return Builder(builder: (context) {
        final s = context.strings;
        final t = context.text;
        return Scaffold(
          backgroundColor: ch.background,
          body: Column(children: [
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
                  decoration: BoxDecoration(color: ch.header, border: Border(bottom: BorderSide(color: ch.hairline))),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                    child: Row(children: [
                      const AppBackButton(style: AppIconButtonStyle.ghost),
                      const SizedBox(width: 4),
                      Avatar(asset: u.avatar, name: u.name, size: 40, grayscale: blocked),
                      const SizedBox(width: AppSpacing.smd),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Flexible(child: Text(u.name, style: t.listTitle.copyWith(color: ch.text), maxLines: 1, overflow: TextOverflow.ellipsis)),
                            if (u.isVerified) ...[const SizedBox(width: 6), const StatusLabel(StatusKind.verified)],
                          ]),
                          const SizedBox(height: 2),
                          Row(children: [
                            StarRating(rating: u.rating, size: 10),
                            const SizedBox(width: 4),
                            NumText('${u.handovers} ', style: t.caption.copyWith(color: ch.textMuted)),
                            Text(s.handovers, style: t.caption.copyWith(color: ch.textMuted)),
                          ]),
                        ]),
                      ),
                      AppIconButton(
                        icon: AppIcons.more,
                        style: AppIconButtonStyle.ghost,
                        semanticLabel: s.more,
                        onPressed: () => showPersonActionsSheet(context, u.id),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: ListingChip(
                listing: l,
                trailing: PriceText(l.price, color: ch.text),
                onTap: () => context.push(Routes.product(l.id)),
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  for (final m in ms)
                    switch (m) {
                      DaySeparator() => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(context.loc(m.label), textAlign: TextAlign.center, style: t.meta.copyWith(color: ch.textFaint)),
                        ),
                      SystemNote() => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            m.amount == null ? context.loc(m.text) : '${context.loc(m.text)} · ${Formatters.amount(m.amount!)} ${s.currency}',
                            textAlign: TextAlign.center,
                            style: t.caption.copyWith(color: ch.textMuted),
                          ),
                        ),
                      TextMessage() => ChatBubble(message: m),
                      PhotoMessage() => ChatPhoto(message: m),
                      DeletedMessage() => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(context.loc(ChatTexts.messageDeleted), style: t.caption.copyWith(color: ch.textMuted)),
                        ),
                      OfferMessage() => OfferDocument(
                          offer: m,
                          listing: l,
                          otherName: u.name,
                          canSendNew: buying && !blocked,
                          onAccept: () => deals.acceptOffer(id, m),
                          onDecline: () => deals.declineOffer(id, m),
                          onWithdraw: () => deals.withdrawOffer(id, m),
                          onCounter: () => showCounterSheet(context, conversationId: id, replyingTo: m, listing: l),
                          onNewOffer: closed ? null : () => showOfferSheet(context, l, conversationId: id),
                        ),
                      ReservationMessage() => ReservationDocument(until: m.until, stage: stage, cancelled: m.cancelled),
                      MeetingMessage() => MeetingDocument(
                          meeting: m,
                          onAgree: () => deals.agreeMeeting(id, m),
                          onOther: () => showMeetingSheet(context, conversationId: id),
                        ),
                      BlockedNotice() => BlockedNoticeBanner(
                          name: u.name,
                          onUnblock: () {
                            deals.unblock(u.id);
                            AppToast.show(context, s.unblocked(u.name));
                          },
                        ),
                    },
                ],
              ),
            ),
            if (!blocked)
              _Composer(
                input: _input,
                onSend: _send,
                onAttach: () => attachChatPhoto(context, id),
                actions: [
                  if (closed)
                    ...[]
                  else if (meetOk) ...[
                    _QuickAction(
                      icon: AppIcons.shield,
                      label: s.startHandover,
                      primary: true,
                      onTap: () {
                        context.read<HandoverController>().start(l.id, conversationId: id);
                        context.push(Routes.handover);
                      },
                    ),
                    _QuickAction(icon: AppIcons.pin, label: s.changePlace, onTap: () => showMeetingSheet(context, conversationId: id)),
                  ] else if (reserved)
                    _QuickAction(icon: AppIcons.pin, label: s.suggestMeetingSpot, primary: true, onTap: () => showMeetingSheet(context, conversationId: id))
                  else ...[
                    if (buying && l.openToOffers) _QuickAction(icon: AppIcons.tag, label: s.makeOffer, primary: true, onTap: () => showOfferSheet(context, l, conversationId: id)),
                    if (buying) _QuickAction(icon: AppIcons.clock, label: s.reserve24, onTap: () => deals.requestReservation(id)),
                    _QuickAction(icon: AppIcons.pin, label: s.suggestMeeting, primary: !buying, onTap: () => showMeetingSheet(context, conversationId: id)),
                  ],
                ],
              ),
          ]),
        );
    });
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap, this.primary = false});
  final AppIcons icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final ch = ChatColors.of(context);
    return AppChip(
      label: label,
      icon: icon,
      onTap: onTap,
      background: primary ? ch.bubbleOut : ch.inputBar,
      foreground: primary ? ch.onBubbleOut : ch.text,
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.input, required this.onSend, required this.onAttach, required this.actions});
  final TextEditingController input;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final ch = ChatColors.of(context);
    final s = context.strings;
    final t = context.text;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: EdgeInsets.fromLTRB(0, 10, 0, bottom > 0 ? bottom : 12),
          decoration: BoxDecoration(color: ch.header, border: Border(top: BorderSide(color: ch.hairline))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (actions.isNotEmpty) ChipScroller(padding: const EdgeInsets.symmetric(horizontal: 16), children: actions),
            const SizedBox(height: AppSpacing.smd),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                AppIconButton(
                  icon: AppIcons.image,
                  semanticLabel: s.attachPhoto,
                  size: 46,
                  onPressed: onAttach,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: ch.inputBar, borderRadius: BorderRadius.circular(AppRadius.pill)),
                    alignment: Alignment.center,
                    child: TextField(
                      controller: input,
                      onSubmitted: (_) => onSend(),
                      textInputAction: TextInputAction.send,
                      style: t.input.copyWith(color: ch.text),
                      cursorColor: ch.bubbleOut,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        hintText: s.message,
                        hintStyle: t.input.copyWith(color: ch.textFaint),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                AppIconButton(
                  icon: AppIcons.send,
                  semanticLabel: s.sendMessage,
                  size: 46,
                  style: AppIconButtonStyle.solid,
                  background: ch.sendKey,
                  color: ch.onSendKey,
                  onPressed: onSend,
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
