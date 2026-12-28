import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/conversation.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/reservation.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/handover/presentation/controllers/handover_controller.dart';
import '../../../features/messages/domain/chat_texts.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/messages/presentation/widgets/chat_documents.dart' show attachChatPhoto, chatPhotoImage;
import '../../../features/messages/presentation/widgets/deal_sheets.dart';
import '../../../features/product/presentation/widgets/offer_sheet.dart';
import '../../../features/product/presentation/widgets/person_actions_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/progress.dart';
import '../../../shared/widgets/indicators/status_label.dart';
import '../../../shared/widgets/indicators/status_path.dart';
import '../../../shared/widgets/layout/map_placeholder.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_deals.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_zoom.dart';
import '../../widgets/ed_stock.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../features/profile/presentation/controllers/transactions_controller.dart';

/// A conversation in the editorial design: a quiet header with the person
/// and the item, black and white bubbles, offers / reservations / meetings
/// as printed slips, and quick actions that follow where the deal stands.
/// While it is open the conversation is read again every few seconds.
class EdConversationScreen extends StatefulWidget {
  const EdConversationScreen({super.key, required this.conversationId});
  final String conversationId;

  @override
  State<EdConversationScreen> createState() => _EdConversationScreenState();
}

class _EdConversationScreenState extends State<EdConversationScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  late final ConversationsController _deals = context.read<ConversationsController>();
  final _focus = FocusNode();
  bool _asked = false;
  bool _loadingOlder = false;
  bool _olderFailed = false;

  /// The message of mine being changed, and what was being written before.
  TextMessage? _editing;
  String _draft = '';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _asked = true;
      _deals.watch(widget.conversationId);
      _deals.markRead(widget.conversationId);
    });
  }

  @override
  void dispose() {
    if (_asked) _deals.unwatch(widget.conversationId);
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The list grows upwards from the newest message, so that a long history
  /// opens at its end and older messages never move what is being read.
  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients || _scroll.offset == 0) return;
      EdMotion.of(context, EdMotion.medium) == Duration.zero
          ? _scroll.jumpTo(0)
          : _scroll.animateTo(0, duration: EdMotion.medium, curve: EdMotion.ease);
    });
  }

  /// Older messages come by themselves near the top. After a failure only
  /// the link at the top asks again.
  void _onScroll() {
    if (_scroll.position.extentAfter < 400 && !_olderFailed && _deals.hasOlder(widget.conversationId)) _loadOlder();
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder) return;
    setState(() => _loadingOlder = true);
    final before = _deals.messages(widget.conversationId).length;
    await _deals.loadOlder(widget.conversationId);
    if (!mounted) return;
    setState(() {
      _loadingOlder = false;
      _olderFailed = _deals.hasOlder(widget.conversationId) && _deals.messages(widget.conversationId).length <= before;
    });
  }

  Future<void> _cancelReservation() async {
    final s = context.stringsNow;
    final ok = await showConfirmSheet(context,
        title: s.cancelReservationQ, message: s.cancelReservationConfirm, confirmLabel: s.cancelReservationShort, cancelLabel: s.keepIt);
    if (ok && await _deals.cancelReservationIn(widget.conversationId) && mounted) {
      AppToast.show(context, s.reservationCancelled, icon: AppIcons.close);
    }
  }

  Future<void> _withdrawRequest() async {
    final s = context.stringsNow;
    final ok = await showConfirmSheet(context,
        title: s.withdrawRequestQ, message: s.withdrawRequestBody, confirmLabel: s.withdrawRequest, cancelLabel: s.keepIt);
    if (ok && await _deals.cancelReservationIn(widget.conversationId) && mounted) {
      AppToast.show(context, s.requestWithdrawn, icon: AppIcons.close);
    }
  }

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    if (_editing case final message?) {
      _stopEditing();
      unawaited(_deals.editMessage(widget.conversationId, message, text));
      return;
    }
    _deals.sendText(widget.conversationId, text);
    _input.clear();
    _scrollToEnd();
  }

  void _startEditing(TextMessage message) {
    if (_editing == null) _draft = _input.text;
    setState(() => _editing = message);
    final text = context.stringsNow.of(message.text);
    _input.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    _focus.requestFocus();
  }

  void _stopEditing() {
    setState(() => _editing = null);
    _input.value = TextEditingValue(text: _draft, selection: TextSelection.collapsed(offset: _draft.length));
    _draft = '';
  }

  Future<void> _messageOptions(ChatMessage message) => showMessageActions(
        context,
        conversationId: widget.conversationId,
        message: message,
        onEdit: _startEditing,
      );

  /// Once somebody is blocked there is no conversation to go back to.
  Future<void> _personActions(String userId) async {
    final blocked = await showPersonActionsSheet(context, userId, conversationId: widget.conversationId);
    if (blocked && mounted && context.isLive) context.canPop() ? context.pop() : context.go(Routes.inbox);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final deals = context.watch<ConversationsController>();
    if (!deals.exists(widget.conversationId)) {
      return deals.isLoading(widget.conversationId) || (context.isLive && !_asked)
          ? Scaffold(backgroundColor: ed.c.ground, body: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)))
          : NotFoundView(message: context.isLive ? s.conversationGone : s.notAvailable);
    }
    final conv = deals.conversation(widget.conversationId);
    final id = conv.id;
    final ms = deals.messages(id);
    final u = context.watch<UserRepository>().byId(conv.userId);
    final l = context.watch<ListingRepository>().byId(conv.listingId);
    final blocked = conv.state == DealState.blocked || deals.isBlocked(conv.userId);
    final stage = deals.stageOf(id);
    final reserved = deals.hasReservation(id);
    final requested = deals.isRequested(id);
    final meetOk = deals.meetingAgreed(id);
    final buying = conv.role == ConversationRole.buying;
    final closed = deals.isClosed(id);
    final live = context.isLive;
    final busy = deals.isBusy(id);
    // Somebody else holds the item: nothing to offer or reserve for now.
    final heldElsewhere = live && l.isReserved && !reserved;
    // With units left, the same buyer can come back after a handover.
    final record = live && (closed || deals.isCompleted(id)) ? context.watch<TransactionsController>().latestFor(l.id, withPerson: u.id) : null;
    final toReview = record != null && !record.rated && record.counterpartId == u.id ? record : null;
    final top = MediaQuery.paddingOf(context).top;

    final review = toReview == null
        ? null
        : EdChip(
            label: s.leaveReview,
            icon: AppIcons.star,
            selected: true,
            onTap: () {
              context.read<HandoverController>().startReview(toReview);
              context.push(Routes.review);
            },
          );
    final actions = <Widget>[
      if (busy)
        const _Busy()
      else if (closed) ...[?review]
      else if (meetOk) ...[
        EdChip(
          label: s.startHandover,
          icon: AppIcons.shield,
          selected: true,
          onTap: () {
            context.read<HandoverController>().start(l.id, conversationId: id);
            context.push(Routes.handover);
          },
        ),
        EdChip(label: s.changePlace, icon: AppIcons.pin, onTap: () => showMeetingSheet(context, conversationId: id)),
        if (deals.canCancelReservation(id)) EdChip(label: s.cancelReservationShort, icon: AppIcons.close, onTap: _cancelReservation),
      ] else if (reserved) ...[
        EdChip(label: s.suggestMeetingSpot, icon: AppIcons.pin, selected: true, onTap: () => showMeetingSheet(context, conversationId: id)),
        if (deals.canCancelReservation(id)) EdChip(label: s.cancelReservationShort, icon: AppIcons.close, onTap: _cancelReservation),
      ] else if (requested) ...[
        // The seller answers on the request itself.
        if (buying) EdChip(label: s.withdrawRequest, icon: AppIcons.close, onTap: _withdrawRequest),
      ] else if (!heldElsewhere) ...[
        ?review,
        if (buying && l.openToOffers && deals.agreedPrice(id) == null) EdChip(label: s.makeOffer, icon: AppIcons.tag, selected: true, onTap: () => showOfferSheet(context, l, conversationId: id)),
        if (buying) EdChip(label: live ? s.requestReservation : s.reserve24, icon: AppIcons.clock, selected: deals.agreedPrice(id) != null, onTap: () => askToReserve(context, id, l)),
        if (deals.canSuggestMeeting(id)) EdChip(label: s.suggestMeeting, icon: AppIcons.pin, selected: !buying, onTap: () => showMeetingSheet(context, conversationId: id)),
      ],
    ];

    Widget entry(ChatMessage m) => switch (m) {
            DaySeparator() => Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Center(child: EdLabel(s.of(m.label), color: ed.c.ink3)),
              ),
            SystemNote() => Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 24),
                child: Text(
                  m.amount == null ? s.of(m.text) : '${s.of(m.text)} · ${Formatters.amount(m.amount!)} ${s.currency}',
                  textAlign: TextAlign.center,
                  style: ed.t.small.copyWith(color: ed.c.ink3),
                ),
              ),
            TextMessage() => _Bubble(message: m, editing: identical(m, _editing), onRetry: () => deals.retryMessage(id, m.clientId!), onOptions: () => _messageOptions(m)),
            PhotoMessage() => _Photo(message: m, onRetry: () => deals.retryMessage(id, m.clientId!), onOptions: () => _messageOptions(m)),
            DeletedMessage() => _Deleted(message: m, onOptions: () => _messageOptions(m)),
            OfferMessage() => _OfferSlip(
                offer: m,
                listing: l,
                otherName: u.name,
                canSendNew: buying && !blocked && !heldElsewhere,
                onAccept: busy ? null : () => deals.acceptOffer(id, m),
                onDecline: busy ? null : () => deals.declineOffer(id, m),
                onWithdraw: busy ? null : () => deals.withdrawOffer(id, m),
                onCounter: busy ? null : () => showCounterSheet(context, conversationId: id, replyingTo: m, listing: l),
                onNewOffer: closed || busy ? null : () => showOfferSheet(context, l, conversationId: id),
              ),
            ReservationMessage() => _ReservationSlip(
                message: m,
                stage: stage,
                multiple: l.isMultiple,
                buyer: buying ? null : u,
                onAccept: busy ? null : () => answerReservationRequest(context, id, accept: true),
                onDecline: busy ? null : () => answerReservationRequest(context, id, accept: false),
              ),
            MeetingMessage() => _MeetingSlip(
                meeting: m,
                onAgree: busy ? null : () => deals.agreeMeeting(id, m),
                onDecline: !live || busy ? null : () => deals.declineMeeting(id, m),
                onOther: () => showMeetingSheet(context, conversationId: id),
              ),
            BlockedNotice() => Padding(
                padding: const EdgeInsets.only(top: 18),
                child: EdNotice(
                  tone: EdTone.danger,
                  icon: AppIcons.block,
                  title: s.youBlocked(u.name),
                  body: s.blockedBody,
                  actions: [
                    EdLabelButton(
                      label: s.unblock,
                      underline: true,
                      color: ed.c.isDark ? ed.c.ink : EdPalette.ink,
                      onTap: () async {
                        if (!await deals.unblock(u.id) || !context.mounted) return;
                        AppToast.show(context, s.unblocked(u.name));
                      },
                    ),
                  ],
                ),
              ),
          };

    return Scaffold(
      backgroundColor: ed.c.ground,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppDimensions.maxContentWidth),
          child: Column(children: [
            // ── header: person ──
            Container(
              padding: EdgeInsets.only(top: top),
              decoration: BoxDecoration(color: ed.c.ground, border: Border(bottom: BorderSide(color: ed.c.line))),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(EdSpace.gutter - 6, EdSpace.sm, EdSpace.gutter - 10, 4),
                  child: Row(children: [
                    const EdBackButton(),
                    const SizedBox(width: 8),
                    // The picture opens larger; the name leads to the profile.
                    EdAvatarButton(
                      asset: u.avatar,
                      name: u.name,
                      child: Avatar(asset: u.avatar, name: u.name, size: 42, grayscale: blocked),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Pressable(
                        onTap: () => context.push(Routes.seller(u.id)),
                        semanticLabel: u.name,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(u.name, style: ed.t.title.copyWith(fontSize: 19), maxLines: 1, overflow: TextOverflow.ellipsis)),
                          if (u.isVerified) ...[const SizedBox(width: 6), AppIcon(AppIcons.shield, size: 13, color: ed.c.ink3)],
                        ]),
                        const SizedBox(height: 2),
                        Text(
                          '★ ${u.ratingText} · ${s.handoversOf(u.handovers)}',
                          style: ed.t.small.copyWith(color: ed.c.ink3, fontSize: 11.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ])),
                    ),
                    EdCircleButton(icon: AppIcons.more, style: EdCircleStyle.plain, semanticLabel: s.more, onPressed: () => _personActions(u.id)),
                  ]),
                ),
                // ── the item ──
                Pressable(
                  onTap: () => context.push(Routes.product(l.id)),
                  semanticLabel: '${context.loc(l.title)}, ${Formatters.amount(l.price)} ${s.currency}',
                  scale: .99,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(EdSpace.gutter, 6, EdSpace.gutter, 12),
                    child: ExcludeSemantics(
                      child: Row(children: [
                        SizedBox(width: 40, height: 48, child: EdPhoto(listing: l, radius: 10, showStatus: false)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(ed.upper('${Formatters.catalogue(l.catalogueNo)} · ${buying ? s.tabBuying : s.tabSelling}'), style: ed.t.index),
                            const SizedBox(height: 2),
                            ContentText(context.loc(l.title), style: ed.t.body.copyWith(color: ed.c.ink, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                        Text('${Formatters.amount(l.price)} ${s.currency}', style: ed.t.price),
                        const SizedBox(width: 4),
                        AppIcon(AppIcons.forward, size: 14, color: ed.c.ink3),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
            // ── messages ──
            Expanded(
              child: Align(
                alignment: Alignment.topCenter,
                child: ListView.builder(
                  controller: _scroll,
                  reverse: true,
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(EdSpace.gutter - 4, 14, EdSpace.gutter - 4, 18),
                  // One more at the top: loading, or the way to older messages.
                  itemCount: ms.length + 1,
                  itemBuilder: (_, i) => i == ms.length
                      ? _Top(
                          loading: deals.isLoading(id) || _loadingOlder,
                          onOlder: deals.hasOlder(id) ? _loadOlder : null,
                          onRetry: deals.loadFailed(id) ? () => deals.watchAgain(id) : null,
                        )
                      : entry(ms[ms.length - 1 - i]),
                ),
              ),
            ),
            if ((heldElsewhere || (live && l.isSold && buying)) && !blocked)
              Padding(
                padding: const EdgeInsets.fromLTRB(EdSpace.gutter, 0, EdSpace.gutter, 10),
                child: Text(l.isSold ? s.soldOutBuyer : s.heldElsewhere, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
              ),
            if (!blocked)
              _Composer(
                input: _input,
                focus: _focus,
                onSend: _send,
                onAttach: () => attachChatPhoto(context, id),
                actions: actions,
                onStopEditing: _editing == null ? null : _stopEditing,
              ),
          ]),
        ),
      ),
    );
  }
}

/// An action on the deal is waiting for its answer.
class _Busy extends StatelessWidget {
  const _Busy();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: context.ed.c.ink, semanticsLabel: context.strings.loadingLabel),
        ),
      );
}

/// "14:05 · Edited · Read" under a message of mine; no "Read" under theirs.
String _stamp(BuildContext context, String time, Delivery delivery, {required bool incoming, bool edited = false}) {
  final s = context.strings;
  if (delivery == Delivery.sending) return s.sendingMessage;
  return [time, if (edited) s.edited, if (delivery == Delivery.read && !incoming) s.messageRead].join(' · ');
}

/// Above the first message shown: a first load, older messages, or a
/// conversation that could not be read.
class _Top extends StatelessWidget {
  const _Top({required this.loading, this.onOlder, this.onRetry});
  final bool loading;
  final VoidCallback? onOlder;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    if (loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: EdSpace.xl),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
      );
    }
    if (onRetry != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: EdSpace.lg),
        child: Column(children: [
          Text(s.conversationFailed, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
          EdLabelButton(label: s.tryAgain, underline: true, onTap: onRetry),
        ]),
      );
    }
    return onOlder == null ? const SizedBox.shrink() : Center(child: EdLabelButton(label: s.earlierMessages, underline: true, onTap: onOlder));
  }
}

/// The place of a message its author deleted for everyone.
class _Deleted extends StatelessWidget {
  const _Deleted({required this.message, required this.onOptions});
  final DeletedMessage message;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final text = context.loc(ChatTexts.messageDeleted);
    return Align(
      alignment: message.incoming ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Semantics(
        label: '$text · ${message.time}',
        excludeSemantics: true,
        child: GestureDetector(
          onLongPress: onOptions,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(border: Border.all(color: ed.c.line), borderRadius: BorderRadius.circular(22)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              AppIcon(AppIcons.block, size: 13, color: ed.c.ink3),
              const SizedBox(width: 8),
              Flexible(child: Text(text, style: ed.t.small.copyWith(color: ed.c.ink3))),
              const SizedBox(width: 8),
              Text(message.time, style: ed.t.index.copyWith(fontSize: 9.5)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A message that did not leave the phone; a tap sends it again.
class _NotSent extends StatelessWidget {
  const _NotSent({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EdLabelButton(label: context.strings.notSent, color: context.ed.c.error, onTap: onRetry);
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.onRetry, required this.onOptions, this.editing = false});
  final TextMessage message;
  final VoidCallback onRetry;
  final VoidCallback onOptions;

  /// Being changed in the composer.
  final bool editing;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    final c = ed.c;
    final incoming = message.incoming;
    final fg = incoming ? c.ink : c.onInverse;
    final bubble = Align(
      alignment: incoming ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
        child: GestureDetector(
          onLongPress: message.delivery == Delivery.sending ? null : onOptions,
          child: AnimatedOpacity(
          duration: EdMotion.of(context, EdMotion.fast),
          opacity: message.delivery == Delivery.sending || editing ? .6 : 1,
          child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 9),
          decoration: BoxDecoration(
            color: incoming ? c.surface : c.inverse,
            border: incoming ? Border.all(color: c.line) : null,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(22),
              topEnd: const Radius.circular(22),
              bottomStart: Radius.circular(incoming ? 6 : 22),
              bottomEnd: Radius.circular(incoming ? 22 : 6),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Align(alignment: AlignmentDirectional.centerStart, child: ContentText(context.loc(message.text), style: ed.t.body.copyWith(color: fg, height: 1.45))),
            const SizedBox(height: 2),
            Text(_stamp(context, message.time, message.delivery, incoming: incoming, edited: message.edited), style: ed.t.index.copyWith(color: fg.withValues(alpha: .55), fontSize: 9.5)),
          ]),
          ),
          ),
        ),
      ),
    );
    if (message.delivery != Delivery.failed) return bubble;
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [bubble, _NotSent(onRetry: onRetry)]);
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.message, required this.onRetry, required this.onOptions});
  final PhotoMessage message;
  final VoidCallback onRetry;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final image = chatPhotoImage(message);
    return Align(
      alignment: message.incoming ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Pressable(
        onTap: () => showEdPhoto(context, image, label: s.photo),
        onLongPress: message.delivery == Delivery.sending ? null : onOptions,
        semanticLabel: '${s.photo} · ${message.time}',
        scale: .98,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          width: MediaQuery.sizeOf(context).width * .58,
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(EdRadius.image),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: Image(
                  image: image,
                  fit: BoxFit.cover,
                  // Room for the photo while it comes, instead of nothing.
                  frameBuilder: (_, child, frame, now) => now || frame != null ? child : ColoredBox(color: ed.c.surface2),
                  errorBuilder: (_, _, _) => ColoredBox(color: ed.c.surface2),
                ),
              ),
            ),
            const SizedBox(height: 4),
            if (message.delivery == Delivery.failed)
              _NotSent(onRetry: onRetry)
            else
              Text(_stamp(context, message.time, message.delivery, incoming: message.incoming), style: ed.t.index.copyWith(fontSize: 9.5)),
          ]),
        ),
      ),
    );
  }
}

/// Shared frame of the printed slips (offer, reservation, meeting).
class _Slip extends StatelessWidget {
  const _Slip({required this.child, this.outgoing = false, this.dimmed = false, this.fullWidth = false, this.tint});
  final Widget child;
  final bool outgoing;
  final bool dimmed;
  final bool fullWidth;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final c = context.ed.c;
    final w = MediaQuery.sizeOf(context).width;
    final bg = tint == null ? c.surface : (c.isDark ? tint!.withValues(alpha: .16) : tint!.withValues(alpha: .55));
    return Align(
      alignment: outgoing ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: AnimatedOpacity(
        duration: EdMotion.of(context, EdMotion.fast),
        opacity: dimmed ? .55 : 1,
        child: Container(
          width: fullWidth ? double.infinity : w * .8,
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(EdRadius.image), border: Border.all(color: c.line)),
          child: child,
        ),
      ),
    );
  }
}

class _SlipHead extends StatelessWidget {
  const _SlipHead({required this.label, required this.kind});
  final String label;
  final StatusKind kind;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Row(children: [
      Expanded(child: Text(ed.upper(label), style: ed.t.label.copyWith(color: ed.c.ink3), maxLines: 1, overflow: TextOverflow.ellipsis)),
      StatusLabel(kind),
    ]);
  }
}

class _OfferSlip extends StatelessWidget {
  const _OfferSlip({
    required this.offer,
    required this.listing,
    required this.otherName,
    required this.canSendNew,
    this.onAccept,
    this.onCounter,
    this.onDecline,
    this.onWithdraw,
    this.onNewOffer,
  });

  final OfferMessage offer;
  final Listing listing;
  final String otherName;
  final bool canSendNew;
  final VoidCallback? onAccept;
  final VoidCallback? onCounter;
  final VoidCallback? onDecline;
  final VoidCallback? onWithdraw;
  final VoidCallback? onNewOffer;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final m = offer;
    final first = otherName.split(' ').first;
    final who = !m.incoming ? s.yourOfferDoc : m.isCounter ? s.counterFrom(first) : s.offerFrom(first);
    final delta = ((m.amount - listing.price) / listing.price * 100).round();
    final kind = switch (m.status) {
      OfferStatus.pending => StatusKind.pending,
      OfferStatus.countered => StatusKind.countered,
      OfferStatus.accepted => StatusKind.accepted,
      OfferStatus.declined => StatusKind.declined,
      OfferStatus.expired => StatusKind.expired,
    };
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    return _Slip(
      outgoing: !m.incoming,
      dimmed: m.isClosed,
      tint: m.status == OfferStatus.pending && m.incoming ? EdPalette.lilac : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SlipHead(label: '${s.offer} ${Formatters.catalogue(m.number)} · ${m.time}', kind: kind),
        const SizedBox(height: 14),
        Text(who, style: muted),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(Formatters.amount(m.amount), style: ed.t.priceLarge.copyWith(fontSize: 40)),
          const SizedBox(width: 6),
          Flexible(child: Text(listing.isMultiple ? '${s.currency} ${s.perUnit}' : s.currency, style: ed.t.label.copyWith(color: ed.c.ink3))),
        ]),
        const SizedBox(height: 4),
        Text('${s.listedAt} ${Formatters.amount(listing.price)} · ${Formatters.ltr('$delta%')}', style: muted),
        if (m.status == OfferStatus.pending) ...[
          const SizedBox(height: 14),
          Row(children: [
            AppIcon(AppIcons.clock, size: 13, color: ed.c.ink3),
            const SizedBox(width: 5),
            Text('${s.expiresIn} ${s.hoursShort(m.hoursLeft)}', style: muted),
            const Spacer(),
            Text(m.incoming ? s.yourMove : s.waitingReply, style: muted.copyWith(color: ed.c.ink)),
          ]),
          const SizedBox(height: 8),
          AppProgressBar(value: m.hoursLeft / 48, color: ed.c.ink),
          if (m.incoming) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: EdButton(label: s.accept, height: 44, expand: true, onPressed: onAccept)),
              const SizedBox(width: 8),
              Expanded(child: EdButton(label: s.counter, height: 44, expand: true, style: EdButtonStyle.outline, onPressed: onCounter)),
            ]),
            const SizedBox(height: 4),
            Center(child: EdLabelButton(label: s.decline, color: ed.c.ink3, onTap: onDecline)),
          ] else
            Align(alignment: AlignmentDirectional.centerStart, child: EdLabelButton(label: s.withdrawOffer, color: ed.c.ink3, onTap: onWithdraw)),
        ],
        if (m.status == OfferStatus.expired) ...[
          const SizedBox(height: 12),
          Text(context.isLive ? s.offerExpired48 : s.offerExpiredBody, style: muted),
          if (canSendNew) ...[
            const SizedBox(height: 10),
            EdButton(label: s.sendNewOffer, height: 44, expand: true, style: EdButtonStyle.outline, onPressed: onNewOffer),
          ],
        ],
      ]),
    );
  }
}

class _ReservationSlip extends StatelessWidget {
  const _ReservationSlip({required this.message, required this.stage, required this.multiple, this.buyer, this.onAccept, this.onDecline});
  final ReservationMessage message;
  final int stage;

  /// The item has several units.
  final bool multiple;

  /// Who asked for the item, when I am the seller.
  final UserProfile? buyer;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final ReservationMessage(:until, :status, :quantity, :price, :variant) = message;
    final hoursLeft = AppClock.hoursUntil(until);
    final when = s.relativeDayTime(until, AppClock.now());
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    final selling = buyer != null;
    return _Slip(
      fullWidth: true,
      dimmed: status.isOver,
      tint: switch (status) {
        ReservationStatus.pending => EdPalette.butter,
        ReservationStatus.confirmed || ReservationStatus.completed => EdPalette.powder,
        _ => null,
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SlipHead(label: s.reservation, kind: context.isLive || status.isOver ? StatusKind.ofReservation(status) : StatusKind.reserved),
        if (variant != null) ...[
          const SizedBox(height: 10),
          Text(context.loc(variant.label), style: ed.t.lead.copyWith(fontWeight: FontWeight.w500)),
        ],
        if (quantity > 1) ...[
          const SizedBox(height: 10),
          Text(price == null ? s.units(quantity) : '${s.units(quantity)} · ${Formatters.amount(price)} ${s.currency}', style: ed.t.price),
        ],
        const SizedBox(height: 12),
        ...switch (status) {
          ReservationStatus.pending => [
              EdAccentText(!selling ? s.pendingApproval : quantity > 1 ? s.wantsUnits(buyer!.firstName, quantity) : s.wantsToReserve(buyer!.firstName), style: ed.t.title),
              const SizedBox(height: 8),
              Text(!selling ? s.pendingApprovalBody(when) : multiple ? s.answerBeforeUnits(when) : s.answerBefore(when), style: muted.copyWith(color: ed.c.ink2)),
              if (selling) ...[
                const SizedBox(height: 14),
                ReservationAnswer(onAccept: onAccept, onDecline: onDecline),
              ],
            ],
          ReservationStatus.confirmed => [
              EdAccentText(selling ? s.heldForBuyer(buyer!.firstName, when) : s.heldUntil(when), style: ed.t.title),
              const SizedBox(height: 12),
              AppProgressBar(value: (hoursLeft / (context.isLive ? 24 : 48)).clamp(0.0, 1.0), color: ed.c.ink),
              const SizedBox(height: 6),
              Row(children: [Expanded(child: Text(s.payAtMeeting, style: muted)), Text(s.hoursShort(hoursLeft), style: muted)]),
              const SizedBox(height: 12),
              StatusPath(stage: stage),
            ],
          ReservationStatus.completed => [
              EdAccentText(s.reservationDone, style: ed.t.title),
              const SizedBox(height: 12),
              StatusPath(stage: stage),
            ],
          _ when !context.isLive => [
              EdAccentText(selling ? s.heldForBuyer(buyer!.firstName, when) : s.heldUntil(when), style: ed.t.title),
            ],
          _ => [Text(reservationOutcome(s, status, selling: selling), style: ed.t.lead.copyWith(fontSize: 16))],
        },
      ]),
    );
  }
}

class _MeetingSlip extends StatelessWidget {
  const _MeetingSlip({required this.meeting, this.onAgree, this.onDecline, this.onOther});
  final MeetingMessage meeting;
  final VoidCallback? onAgree;
  final VoidCallback? onDecline;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final places = context.read<ReferenceRepository>().meetingPlaces;
    final pl = places[meeting.placeIndex.clamp(0, places.length - 1)];
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    return _Slip(
      fullWidth: true,
      dimmed: meeting.status == MeetingStatus.cancelled,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SlipHead(
          label: s.meeting,
          kind: switch (meeting.status) {
            MeetingStatus.agreed => StatusKind.agreed,
            MeetingStatus.pending => StatusKind.pending,
            MeetingStatus.cancelled => StatusKind.cancelled,
          },
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const ClipRRect(borderRadius: BorderRadius.all(Radius.circular(16)), child: MapPlaceholder(height: 76, width: 76, zoneSize: 46)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ContentText(meeting.place ?? context.loc(pl.name), style: ed.t.lead.copyWith(fontSize: 16, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              Text(s.dayDateTime(meeting.at), style: muted.copyWith(color: ed.c.ink2)),
              if (meeting.place == null) Text('${context.loc(pl.note)} · ${pl.distance}', style: muted),
            ]),
          ),
        ]),
        if (meeting.status == MeetingStatus.pending && !meeting.incoming) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text(s.waitingForAnswer, style: muted.copyWith(color: ed.c.ink))),
            EdLabelButton(label: s.changePlace, color: ed.c.ink3, onTap: onOther),
          ]),
        ] else if (meeting.status == MeetingStatus.pending) ...[
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: EdButton(label: s.agree, height: 44, expand: true, onPressed: onAgree)),
            const SizedBox(width: 8),
            Expanded(child: EdButton(label: s.otherPlace, height: 44, expand: true, style: EdButtonStyle.outline, onPressed: onOther)),
          ]),
          if (onDecline != null) Center(child: EdLabelButton(label: s.decline, color: ed.c.ink3, onTap: onDecline)),
        ],
      ]),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.input, required this.focus, required this.onSend, required this.onAttach, required this.actions, this.onStopEditing});
  final TextEditingController input;
  final FocusNode focus;

  /// Set while a message is being changed instead of written.
  final VoidCallback? onStopEditing;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final c = ed.c;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(0, 10, 0, bottom > 0 ? bottom : 12),
      decoration: BoxDecoration(color: c.ground, border: Border(top: BorderSide(color: c.line))),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (onStopEditing != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(EdSpace.gutter, 0, EdSpace.gutter - 8, 4),
            child: Row(children: [
              AppIcon(AppIcons.edit, size: 15, color: c.ink3),
              const SizedBox(width: 8),
              Expanded(child: Text(s.editingMessage, style: ed.t.small.copyWith(color: c.ink3))),
              EdCircleButton(icon: AppIcons.close, style: EdCircleStyle.plain, semanticLabel: s.cancel, onPressed: onStopEditing),
            ]),
          )
        else if (actions.isNotEmpty) ...[
          EdChipRow(padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter - 4), children: actions),
          const SizedBox(height: 8),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter - 8),
          child: Row(children: [
            if (onStopEditing == null) ...[
              EdCircleButton(icon: AppIcons.image, semanticLabel: s.attachPhoto, size: 46, onPressed: onAttach),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: c.line)),
                alignment: Alignment.center,
                child: TextField(
                  controller: input,
                  focusNode: focus,
                  onSubmitted: (_) => onSend(),
                  minLines: 1,
                  maxLines: 4,
                  // The limit of the backend, without a counter.
                  inputFormatters: [LengthLimitingTextInputFormatter(2000)],
                  textInputAction: TextInputAction.send,
                  style: ed.t.body.copyWith(color: c.ink),
                  cursorColor: c.ink,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: s.message,
                    hintStyle: ed.t.body.copyWith(color: c.ink3),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            EdCircleButton(icon: onStopEditing == null ? AppIcons.send : AppIcons.check, semanticLabel: onStopEditing == null ? s.sendMessage : s.save, size: 46, style: EdCircleStyle.inverse, onPressed: onSend),
          ]),
        ),
      ]),
    );
  }
}
