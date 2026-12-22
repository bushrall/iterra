import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/routes/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../data/repositories/listing_repository.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../data/repositories/user_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/cards/info_blocks.dart';
import '../../../../shared/widgets/dialogs/app_bottom_sheet.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../../../../shared/widgets/indicators/item_plate.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/progress.dart';
import '../../../../shared/widgets/indicators/status_path.dart';
import '../../../../shared/widgets/feedback/not_found_view.dart';
import '../../../../shared/widgets/layout/app_scaffold.dart';
import '../../../../shared/widgets/navigation/app_top_bar.dart';
import '../../../handover/presentation/controllers/handover_controller.dart';
import '../../../messages/presentation/controllers/conversations_controller.dart';

/// Reservation details: deadline, meeting, handover arrangements in one
/// place; or, when expired, what happened and what to do.
class ReservationScreen extends StatelessWidget {
  const ReservationScreen({super.key, required this.listingId});
  final String listingId;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final t = context.text;
    final c = context.colors;
    final deals = context.watch<ConversationsController>();
    final r = deals.reservationFor(listingId);
    if (r == null) {
      return NotFoundView(message: s.reservationNotFound);
    }
    final l = context.watch<ListingRepository>().byId(listingId);
    final seller = context.read<UserRepository>().byId(l.sellerId);
    final places = context.read<ReferenceRepository>().meetingPlaces;
    final meeting = deals.agreedMeeting(r.conversationId);
    final place = places[(meeting?.placeIndex ?? 0).clamp(0, places.length - 1)];

    Future<void> cancel() async {
      final ok = await showConfirmSheet(
        context,
        title: s.cancelReservationQ,
        message: s.cancelReservationBody(seller.firstName),
        confirmLabel: s.cancel,
        cancelLabel: s.keepIt,
      );
      if (!ok || !context.mounted) return;
      deals.cancelReservation(listingId);
      AppToast.show(context, s.reservationCancelled, icon: AppIcons.close);
      context.go('${Routes.saved}?tab=res');
    }

    return AppScaffold(
      topSafeArea: false,
      slivers: [
        SliverAppTopBar(actions: [NumText(r.code, style: t.meta)]),
        SliverPad(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 96, child: ItemPlate.listing(l, aspectRatio: 4 / 5, showNumber: true)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.reservation, style: t.meta),
                  const SizedBox(height: 4),
                  Text(context.loc(l.title), style: t.productName),
                  const SizedBox(height: AppSpacing.sm),
                  PriceText.large(l.price, size: 32),
                ]),
              ),
            ]),
            if (r.expired) ...[
              const SizedBox(height: AppSpacing.lg),
              AppBanner(icon: AppIcons.clock, tone: BannerTone.warning, title: s.expiredYesterday, body: s.expiredBody),
              const SizedBox(height: AppSpacing.lg),
              AppButton.primary(
                label: s.askReserveAgain,
                expand: true,
                onPressed: () => context.push(Routes.conversation(deals.openThreadFor(l))),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton.text(label: s.backToSaved, expand: true, onPressed: () => context.go(Routes.saved)),
            ] else ...[
              const SizedBox(height: AppSpacing.xxl),
              StatusPath(stage: r.meetingAgreed ? 2 : 1),
              const SizedBox(height: AppSpacing.xxl),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.surface2, borderRadius: AppRadius.cardAll),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [Expanded(child: Text(s.heldUntilLabel, style: t.meta)), NumText('${Formatters.dayMonth(r.heldUntil)} · ${Formatters.clock(r.heldUntil)}', style: t.small.copyWith(color: c.textPrimary))]),
                  const SizedBox(height: AppSpacing.md),
                  AppProgressBar(value: (r.hoursLeft / 48).clamp(0.0, 1.0)),
                  const SizedBox(height: AppSpacing.sm),
                  Text(s.hoursLeftExtend(r.hoursLeft), style: t.caption),
                ]),
              ),
              const SizedBox(height: AppSpacing.xxl),
              Text(s.meeting, style: t.meta),
              const SizedBox(height: AppSpacing.sm),
              SpecList.text(context, [
                (s.place, r.meetingAgreed ? context.loc(place.name) : s.notSetYet),
                (s.when, r.meetingAgreed && meeting != null ? s.dayDateTime(meeting.at) : s.notSetYet),
                (s.payment, s.cashInPerson),
                (s.seller, seller.name),
              ]),
              const SizedBox(height: AppSpacing.xxl),
              AppButton.commit(
                label: s.startHandover,
                icon: AppIcons.shield,
                expand: true,
                onPressed: () {
                  context.read<HandoverController>().start(l.id, conversationId: r.conversationId);
                  context.push(Routes.handover);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton.secondary(label: s.openChat, icon: AppIcons.chat, expand: true, onPressed: () => context.push(Routes.conversation(r.conversationId))),
              const SizedBox(height: AppSpacing.sm),
              AppButton.text(label: s.cancelReservation, expand: true, foreground: c.destructive, onPressed: cancel),
            ],
          ]),
        ),
      ],
    );
  }
}
