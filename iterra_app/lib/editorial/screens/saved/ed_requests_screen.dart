import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes/route_names.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/bidi_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/reservation.dart';
import '../../../data/repositories/listing_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/status_label.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_deals.dart';
import '../../widgets/ed_layout.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_text.dart';
import '../../widgets/ed_stock.dart';

/// What buyers ask me for: requests to answer first, then the items I hold
/// for somebody, then what is over. Each one shows the item, the buyer, when
/// they asked and until when I can answer.
class EdReservationRequestsScreen extends StatefulWidget {
  const EdReservationRequestsScreen({super.key});

  @override
  State<EdReservationRequestsScreen> createState() => _EdReservationRequestsScreenState();
}

class _EdReservationRequestsScreenState extends State<EdReservationRequestsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ConversationsController>().refreshReservations();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final deals = context.watch<ConversationsController>();
    final all = deals.reservationRequests;
    final pending = all.where((r) => r.status == ReservationStatus.pending).toList();
    final confirmed = all.where((r) => r.status == ReservationStatus.confirmed).toList();
    final past = all.where((r) => !r.status.isOpen).toList();
    return EdScaffold(
      onRefresh: deals.refreshReservations,
      slivers: [
        const SliverToBoxAdapter(child: EdTopBar(leading: EdBackButton())),
        SliverToBoxAdapter(
          child: EdEntrance(child: _Header(title: s.requestsTitle, body: s.requestsBody)),
        ),
        if (all.isEmpty) SliverToBoxAdapter(child: EdEmptyState(title: s.noRequests, body: s.noRequestsBody)),
        for (final (title, items) in [(s.toAnswer, pending), (s.confirmedReservations, confirmed), (s.pastReservations, past)])
          if (items.isNotEmpty) ...[
            SliverToBoxAdapter(child: EdIndexHeader(index: '${items.length}', title: title)),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: EdSpace.gutter),
              sliver: SliverList.builder(itemCount: items.length, itemBuilder: (_, i) => _Request(key: ValueKey(items[i].serverId), request: items[i])),
            ),
          ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Padding(
      padding: const EdgeInsets.fromLTRB(EdSpace.gutter, EdSpace.md, EdSpace.gutter, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(header: true, child: EdAccentText(title, style: ed.t.display)),
        const SizedBox(height: EdSpace.md),
        Text(body, style: ed.t.body),
      ]),
    );
  }
}

class _Request extends StatelessWidget {
  const _Request({super.key, required this.request});
  final Reservation request;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final r = request;
    final l = context.watch<ListingRepository>().byId(r.listingId);
    final buyer = context.watch<UserRepository>().byId(r.buyerId ?? '');
    final deals = context.watch<ConversationsController>();
    final busy = deals.isBusy(r.conversationId);
    final now = AppClock.now();
    final muted = ed.t.small.copyWith(color: ed.c.ink3);
    return AnimatedOpacity(
      duration: EdMotion.of(context, EdMotion.fast),
      opacity: r.status.isOpen ? 1 : .6,
      child: Container(
        margin: const EdgeInsets.only(bottom: EdSpace.md),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: ed.c.surface, borderRadius: BorderRadius.circular(EdRadius.image), border: Border.all(color: ed.c.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Pressable(
            onTap: () => context.push(Routes.product(l.id)),
            semanticLabel: context.loc(l.title),
            scale: .99,
            child: ExcludeSemantics(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 64, height: 76, child: EdPhoto(listing: l, radius: 14, showStatus: false)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text(r.code, style: ed.t.index)), StatusLabel(StatusKind.ofReservation(r.status))]),
                    const SizedBox(height: 4),
                    ContentText(context.loc(l.title), style: ed.t.lead.copyWith(fontSize: 16, fontWeight: FontWeight.w500), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(r.quantity > 1 ? '${s.units(r.quantity)} · ${Formatters.amount(r.price ?? l.price)} ${s.currency}' : '${Formatters.amount(r.price ?? l.price)} ${s.currency}', style: ed.t.price),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          Pressable(
            onTap: () => context.push(Routes.seller(buyer.id)),
            semanticLabel: '${s.viewProfile}: ${buyer.name}',
            scale: .99,
            child: ExcludeSemantics(
              child: Row(children: [
                Avatar(asset: buyer.avatar, name: buyer.name, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(BidiText.isolateIn(context, buyer.name), style: ed.t.body.copyWith(color: ed.c.ink, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('★ ${buyer.ratingText} · ${s.handoversOf(buyer.handovers)}', style: muted, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                AppIcon(AppIcons.forward, size: 14, color: ed.c.ink3),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          for (final (label, value) in edVariantRows(context, r.variant)) _Fact(label, value),
          if (l.isMultiple) ...[
            _Fact(s.quantity, '${r.quantity}'),
            if (r.status == ReservationStatus.pending)
              _Fact(s.stockLeftLabel, '${l.variants.where((v) => v.choice == r.variant).firstOrNull?.available ?? l.available}'),
          ],
          if (r.requestedAt != null) _Fact(s.requestDate, '${Formatters.date(r.requestedAt!)} · ${Formatters.clock(r.requestedAt!)}'),
          if (r.status.isOpen)
            _Fact(r.status == ReservationStatus.pending ? s.answerUntil : s.heldUntilLabel, s.relativeDayTime(r.heldUntil, now))
          else
            Text(reservationOutcome(s, r.status, selling: true), style: muted),
          if (r.status == ReservationStatus.pending) ...[
            const SizedBox(height: 12),
            ReservationAnswer(
              onAccept: busy ? null : () => answerReservationRequest(context, r.conversationId, accept: true),
              onDecline: busy ? null : () => answerReservationRequest(context, r.conversationId, accept: false),
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: EdLabelButton(label: s.openChat, icon: AppIcons.chat, onTap: () => context.push(Routes.conversation(r.conversationId))),
          ),
        ]),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ed = context.ed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(label, style: ed.t.small.copyWith(color: ed.c.ink3))),
        Text(value, style: ed.t.small.copyWith(color: ed.c.ink)),
      ]),
    );
  }
}
