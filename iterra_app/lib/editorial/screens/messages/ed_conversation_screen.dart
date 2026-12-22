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
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/handover/presentation/controllers/handover_controller.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../features/messages/presentation/widgets/chat_documents.dart' show attachChatPhoto, chatPhotoImage, showChatPhoto;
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
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_photo.dart';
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
  int _lastCount = 0;
  bool _asked = false;
  bool _keepPosition = false;

  @override
  void initState() {
    super.initState();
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
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      EdMotion.of(context, EdMotion.medium) == Duration.zero
          ? _scroll.jumpTo(end)
          : _scroll.animateTo(end, duration: EdMotion.medium, curve: EdMotion.ease);
    });
  }

  /// Opens at the newest message. The list measures itself while it is
  /// scrolled, so a long history needs a few steps.
  void _jumpToEnd([int steps = 12]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (_scroll.offset >= end || steps == 0) return;
      _scroll.jumpTo(end);
      _jumpToEnd(steps - 1);
    });
  }

  Future<void> _loadOlder() async {
    final fromEnd = _scroll.position.maxScrollExtent - _scroll.offset;
    _keepPosition = true;
    await _deals.loadOlder(widget.conversationId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _keepPosition = false;
      if (mounted && _scroll.hasClients) _scroll.jumpTo((_scroll.position.maxScrollExtent - fromEnd).clamp(0, _scroll.position.maxScrollExtent));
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

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    context.read<ConversationsController>().sendText(widget.conversationId, text);
    _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final deals = context.watch<ConversationsController>();
    if (!deals.exists(widget.conversationId)) {
      return deals.isLoading(widget.conversationId) || (context.isLive && !_asked)
          ? Scaffold(backgroundColor: ed.c.ground, body: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)))
          : NotFoundView(message: s.notAvailable);
    }
    final conv = deals.conversation(widget.conversationId);
    final id = conv.id;
    final ms = deals.messages(id);
    if (ms.length != _lastCount) {
      final opening = context.isLive && _lastCount <= 1;
      _lastCount = ms.length;
      if (!_keepPosition) opening ? _jumpToEnd() : _scrollToEnd();
    }
    final u = context.watch<UserRepository>().byId(conv.userId);
    final l = context.watch<ListingRepository>().byId(conv.listingId);
    final blocked = conv.state == DealState.blocked || deals.isBlocked(conv.userId);
    final stage = deals.stageOf(id);
    final reserved = deals.hasReservation(id);
    final meetOk = deals.meetingAgreed(id);
    final buying = conv.role == ConversationRole.buying;
    final closed = deals.isClosed(id);
    final live = context.isLive;
    final busy = deals.isBusy(id);
    // Somebody else holds the item: nothing to offer or reserve for now.
    final heldElsewhere = live && l.isReserved && !reserved;
    final record = live && closed ? context.watch<TransactionsController>().latestFor(l.id) : null;
    final toReview = record != null && !record.rated && record.counterpartId == u.id ? record : null;
    final top = MediaQuery.paddingOf(context).top;

    final actions = <Widget>[
      if (busy)
        const _Busy()
      else if (closed) ...[
        if (toReview != null)
          EdChip(
            label: s.leaveReview,
            icon: AppIcons.star,
            selected: true,
            onTap: () {
              context.read<HandoverController>().startReview(toReview);
              context.push(Routes.review);
            },
          ),
      ]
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
      ] else if (!heldElsewhere) ...[
        if (buying && l.openToOffers && deals.agreedPrice(id) == null) EdChip(label: s.makeOffer, icon: AppIcons.tag, selected: true, onTap: () => showOfferSheet(context, l, conversationId: id)),
        if (buying) EdChip(label: s.reserve24, icon: AppIcons.clock, selected: deals.agreedPrice(id) != null, onTap: () => deals.requestReservation(id)),
        if (deals.canSuggestMeeting(id)) EdChip(label: s.suggestMeeting, icon: AppIcons.pin, selected: !buying, onTap: () => showMeetingSheet(context, conversationId: id)),
      ],
    ];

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
                    Pressable(
                      onTap: () => context.push(Routes.seller(u.id)),
                      semanticLabel: u.name,
                      child: Avatar(asset: u.avatar, name: u.name, size: 42, grayscale: blocked),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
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
                      ]),
                    ),
                    EdCircleButton(icon: AppIcons.more, style: EdCircleStyle.plain, semanticLabel: s.more, onPressed: () => showPersonActionsSheet(context, u.id)),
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
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(EdSpace.gutter - 4, 14, EdSpace.gutter - 4, 18),
                children: [
                  if (deals.hasOlder(id)) Center(child: EdLabelButton(label: s.earlierMessages, underline: true, onTap: _loadOlder)),
                  if (deals.isLoading(id))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: EdSpace.xl),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: ed.c.ink, semanticsLabel: s.loadingLabel)),
                    ),
                  for (final m in ms)
                    switch (m) {
                      DaySeparator() => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Center(child: EdLabel(context.loc(m.label), color: ed.c.ink3)),
                        ),
                      SystemNote() => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 24),
                          child: Text(
                            m.amount == null ? context.loc(m.text) : '${context.loc(m.text)} · ${Formatters.amount(m.amount!)} ${s.currency}',
                            textAlign: TextAlign.center,
                            style: ed.t.small.copyWith(color: ed.c.ink3),
                          ),
                        ),
                      TextMessage() => _Bubble(message: m, onRetry: () => deals.retryMessage(id, m.clientId!)),
                      PhotoMessage() => _Photo(message: m, onRetry: () => deals.retryMessage(id, m.clientId!)),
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
                      ReservationMessage() => _ReservationSlip(message: m, stage: stage, buyerName: buying ? null : u.firstName),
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
                    },
                ],
              ),
            ),
            if (heldElsewhere && !blocked)
              Padding(
                padding: const EdgeInsets.fromLTRB(EdSpace.gutter, 0, EdSpace.gutter, 10),
                child: Text(s.heldElsewhere, textAlign: TextAlign.center, style: ed.t.small.copyWith(color: ed.c.ink3)),
              ),
            if (!blocked) _Composer(input: _input, onSend: _send, onAttach: () => attachChatPhoto(context, id), actions: actions),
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

/// "14:05 · Read" under a message of mine; the time alone under theirs.
String _stamp(BuildContext context, String time, Delivery delivery, {required bool incoming}) => switch (delivery) {
      Delivery.sending => context.strings.sendingMessage,
      Delivery.read when !incoming => '$time · ${context.strings.messageRead}',
      _ => time,
    };

/// A message that did not leave the phone; a tap sends it again.
class _NotSent extends StatelessWidget {
  const _NotSent({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EdLabelButton(label: context.strings.notSent, color: context.ed.c.error, onTap: onRetry);
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.onRetry});
  final TextMessage message;
  final VoidCallback onRetry;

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
            Text(_stamp(context, message.time, message.delivery, incoming: incoming), style: ed.t.index.copyWith(color: fg.withValues(alpha: .55), fontSize: 9.5)),
          ]),
        ),
      ),
    );
    if (message.delivery != Delivery.failed) return bubble;
    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [bubble, _NotSent(onRetry: onRetry)]);
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.message, required this.onRetry});
  final PhotoMessage message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final image = chatPhotoImage(message);
    return Align(
      alignment: message.incoming ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Pressable(
        onTap: () => showChatPhoto(context, image),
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
                child: Image(image: image, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: ed.c.surface2)),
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
          Text(s.currency, style: ed.t.label.copyWith(color: ed.c.ink3)),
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
  const _ReservationSlip({required this.message, required this.stage, this.buyerName});
  final ReservationMessage message;
  final int stage;

  /// Who holds the item, when I am the seller.
  final String? buyerName;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final ReservationMessage(:until, :cancelled, :expired) = message;
    final hoursLeft = AppClock.hoursUntil(until);
    final when = s.relativeDayTime(until, AppClock.now());
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    final done = context.isLive && stage >= 3 && !cancelled;
    return _Slip(
      fullWidth: true,
      dimmed: cancelled,
      tint: cancelled ? null : EdPalette.powder,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _SlipHead(label: s.reservation, kind: expired ? StatusKind.expired : cancelled ? StatusKind.cancelled : done ? StatusKind.sold : StatusKind.reserved),
        const SizedBox(height: 12),
        // A closed hold in the live app says nothing about dates any more.
        if (cancelled && context.isLive)
          Text(s.reservationEnded, style: ed.t.lead.copyWith(fontSize: 16))
        else if (done) ...[
          EdAccentText(s.reservationDone, style: ed.t.title),
          const SizedBox(height: 12),
          StatusPath(stage: stage),
        ]
        else ...[
        EdAccentText(buyerName == null ? s.heldUntil(when) : s.heldForBuyer(buyerName!, when), style: ed.t.title),
        const SizedBox(height: 12),
        AppProgressBar(value: (hoursLeft / (context.isLive ? 24 : 48)).clamp(0.0, 1.0), color: ed.c.ink),
        const SizedBox(height: 6),
        Row(children: [Expanded(child: Text(s.payAtMeeting, style: muted)), Text(s.hoursShort(hoursLeft), style: muted)]),
        const SizedBox(height: 12),
        StatusPath(stage: stage),
        ],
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
  const _Composer({required this.input, required this.onSend, required this.onAttach, required this.actions});
  final TextEditingController input;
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
        if (actions.isNotEmpty) ...[EdChipRow(padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter - 4), children: actions), const SizedBox(height: 8)],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter - 8),
          child: Row(children: [
            EdCircleButton(icon: AppIcons.image, semanticLabel: s.attachPhoto, size: 46, onPressed: onAttach),
            const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(EdRadius.pill), border: Border.all(color: c.line)),
                alignment: Alignment.center,
                child: TextField(
                  controller: input,
                  onSubmitted: (_) => onSend(),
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
            EdCircleButton(icon: AppIcons.send, semanticLabel: s.sendMessage, size: 46, style: EdCircleStyle.inverse, onPressed: onSend),
          ]),
        ),
      ]),
    );
  }
}
