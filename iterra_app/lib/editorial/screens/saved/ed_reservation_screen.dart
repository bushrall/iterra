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
import '../../../data/repositories/reference_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../../features/handover/presentation/controllers/handover_controller.dart';
import '../../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../shared/widgets/feedback/app_toast.dart';
import '../../../shared/widgets/feedback/not_found_view.dart';
import '../../../shared/widgets/indicators/avatar.dart';
import '../../../shared/widgets/indicators/progress.dart';
import '../../../shared/widgets/indicators/status_label.dart';
import '../../../shared/widgets/indicators/status_path.dart';
import '../../../shared/widgets/layout/pressable.dart';
import '../../design/ed_palette.dart';
import '../../design/ed_theme.dart';
import '../../design/ed_tokens.dart';
import '../../widgets/ed_buttons.dart';
import '../../widgets/ed_deals.dart';
import '../../widgets/ed_page.dart';
import '../../widgets/ed_photo.dart';
import '../../widgets/ed_stock.dart';
import '../../widgets/ed_text.dart';
import '../../../app/app_mode.dart';

/// A reservation: the item, the deadline, the meeting and the handover in
/// one place; or, when expired, what happened and what to do.
class EdReservationScreen extends StatelessWidget {
  const EdReservationScreen({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final ed = context.ed;
    final deals = context.watch<ConversationsController>();
    final r = deals.reservationFor(listingId);
    if (r == null) return NotFoundView(message: s.reservationNotFound);
    final pending = r.status == ReservationStatus.pending;
    final l = context.watch<ListingRepository>().byId(listingId);
    final live = context.isLive;
    final price = r.price ?? l.price;
    final seller = context.watch<UserRepository>().byId(l.sellerId);
    final places = context.read<ReferenceRepository>().meetingPlaces;
    final meeting = deals.agreedMeeting(r.conversationId);
    final place = meeting?.place ?? context.loc(places[(meeting?.placeIndex ?? 0).clamp(0, places.length - 1)].name);

    Future<void> cancel() async {
      final ok = await showConfirmSheet(
        context,
        title: s.cancelReservationQ,
        message: live ? s.cancelReservationConfirm : s.cancelReservationBody(seller.firstName),
        confirmLabel: live ? s.cancelReservationShort : s.cancel,
        cancelLabel: s.keepIt,
      );
      if (!ok || !context.mounted) return;
      if (!await deals.cancelReservation(listingId) || !context.mounted) return;
      AppToast.show(context, s.reservationCancelled, icon: AppIcons.close);
      context.go('${Routes.saved}?tab=res');
    }

    Future<void> withdraw() async {
      final ok = await showConfirmSheet(context,
          title: s.withdrawRequestQ, message: s.withdrawRequestBody, confirmLabel: s.withdrawRequest, cancelLabel: s.keepIt);
      if (!ok || !await deals.cancelReservation(listingId) || !context.mounted) return;
      AppToast.show(context, s.requestWithdrawn, icon: AppIcons.close);
    }

    return EdPage(
      trailing: [Padding(padding: const EdgeInsets.only(right: 6), child: Text(r.code, style: ed.t.index))],
      children: [
        Pressable(
          onTap: () => context.push(Routes.product(l.id)),
          semanticLabel: context.loc(l.title),
          scale: .99,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SizedBox(width: 120, child: EdPhoto(listing: l, aspectRatio: 4 / 5, showStatus: false)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                EdLabel(s.reservation, color: ed.c.ink3),
                const SizedBox(height: 6),
                ContentText(edUnitsOf(context, context.loc(l.title), r.quantity), style: ed.t.title),
                const SizedBox(height: 10),
                FittedBox(fit: BoxFit.scaleDown, child: Text('${Formatters.amount(price)} ${s.currency}', style: ed.t.priceLarge)),
              ]),
            ),
          ]),
        ),
        if (live) ...[
          const SizedBox(height: EdSpace.lg),
          Align(alignment: AlignmentDirectional.centerStart, child: StatusLabel(StatusKind.ofReservation(r.status))),
        ],
        if (pending) ...[
          const SizedBox(height: EdSpace.lg),
          EdNotice(
            tone: EdTone.warning,
            icon: AppIcons.clock,
            title: edPlain(s.pendingApproval),
            body: s.pendingApprovalBody(s.relativeDayTime(r.heldUntil, AppClock.now())),
          ),
          const SizedBox(height: EdSpace.lg),
          EdSpecTable(rows: [
            ...edVariantRows(context, r.variant),
            if (l.isMultiple) (s.quantity, '${r.quantity}'),
            if (r.requestedAt != null) (s.requestDate, '${Formatters.date(r.requestedAt!)} · ${Formatters.clock(r.requestedAt!)}'),
            (s.answerUntil, s.relativeDayTime(r.heldUntil, AppClock.now())),
            (s.seller, seller.name),
          ]),
          EdActions(children: [
            EdButton(label: s.openChat, icon: AppIcons.chat, expand: true, onPressed: () => context.push(Routes.conversation(r.conversationId))),
            EdButton(label: s.withdrawRequest, style: EdButtonStyle.ghost, expand: true, onPressed: deals.isBusy(r.conversationId) ? null : withdraw),
          ]),
        ] else if (!r.status.isOpen) ...[
          const SizedBox(height: EdSpace.lg),
          EdNotice(
            tone: r.status == ReservationStatus.completed ? EdTone.success : EdTone.warning,
            icon: r.status == ReservationStatus.completed ? AppIcons.check : AppIcons.clock,
            title: live ? reservationOutcome(s, r.status, selling: false) : s.expiredYesterday,
            body: !live ? s.expiredBody : l.isActive ? s.reservationEndedBody : null,
          ),
          EdActions(children: [
            if (!live || l.isActive)
              EdButton(label: s.askReserveAgain, expand: true, onPressed: () => context.push(Routes.conversation(deals.openThreadFor(l)))),
            EdButton(label: s.backToSaved, style: EdButtonStyle.ghost, expand: true, onPressed: () => context.go(Routes.saved)),
          ]),
        ] else ...[
          const SizedBox(height: EdSpace.xxl),
          StatusPath(stage: r.meetingAgreed ? 2 : 1),
          const SizedBox(height: EdSpace.xl),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            decoration: BoxDecoration(
              color: ed.c.isDark ? EdPalette.powder.withValues(alpha: .18) : EdPalette.powder,
              borderRadius: BorderRadius.circular(EdRadius.image),
            ),
            child: Builder(builder: (context) {
              final fg = ed.c.isDark ? ed.c.ink : EdPalette.ink;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text(ed.upper(s.heldUntilLabel), style: ed.t.label.copyWith(color: fg.withValues(alpha: .65)))),
                  Text('${Formatters.dayMonth(r.heldUntil)} · ${Formatters.clock(r.heldUntil)}', style: ed.t.price.copyWith(color: fg)),
                ]),
                const SizedBox(height: 14),
                Text(s.hoursShort(r.hoursLeft), style: ed.t.display.copyWith(color: fg)),
                const SizedBox(height: 10),
                AppProgressBar(value: (r.hoursLeft / (live ? 24 : 48)).clamp(0.0, 1.0), color: fg),
                const SizedBox(height: 8),
                Text(live ? s.payAtMeeting : s.hoursLeftExtend(r.hoursLeft), style: ed.t.small.copyWith(color: fg.withValues(alpha: .75))),
              ]);
            }),
          ),
          EdSectionLabel(s.meeting, index: '01'),
          EdSpecTable(rows: [
            ...edVariantRows(context, r.variant),
            if (l.isMultiple) (s.quantity, '${r.quantity}'),
            (s.place, r.meetingAgreed ? place : s.notSetYet),
            (s.when, r.meetingAgreed && meeting != null ? s.dayDateTime(meeting.at) : s.notSetYet),
            (s.payment, s.cashInPerson),
            (s.seller, seller.name),
          ]),
          const SizedBox(height: EdSpace.sm),
          EdRow(
            leading: Avatar(asset: seller.avatar, name: seller.name, size: 40),
            title: seller.name,
            subtitle: '★ ${seller.ratingText} · ${s.handoversOf(seller.handovers)}',
            chevron: true,
            divider: false,
            onTap: () => context.push(Routes.seller(seller.id)),
          ),
          EdActions(children: [
            EdButton(
              label: s.startHandover,
              icon: AppIcons.shield,
              expand: true,
              onPressed: () {
                context.read<HandoverController>().start(l.id, conversationId: r.conversationId);
                context.push(Routes.handover);
              },
            ),
            EdButton(label: s.openChat, icon: AppIcons.chat, style: EdButtonStyle.outline, expand: true, onPressed: () => context.push(Routes.conversation(r.conversationId))),
            EdButton(label: s.cancelReservation, style: EdButtonStyle.ghost, expand: true, onPressed: cancel),
          ]),
        ],
      ],
    );
  }
}
