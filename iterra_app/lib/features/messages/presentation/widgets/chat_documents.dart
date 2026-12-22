import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/theme_context.dart';
import '../../../../core/icons/app_icons.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/app_clock.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/conversation.dart';
import '../../../../data/models/listing.dart';
import '../../../../data/repositories/reference_repository.dart';
import '../../../../shared/widgets/buttons/app_button.dart';
import '../../../../shared/widgets/feedback/app_banner.dart';
import '../../../../shared/widgets/indicators/price_text.dart';
import '../../../../shared/widgets/indicators/progress.dart';
import '../../../../shared/widgets/indicators/status_label.dart';
import '../../../../shared/widgets/indicators/status_path.dart';
import '../../../../shared/widgets/layout/accent_text.dart';
import '../../../../shared/widgets/layout/map_placeholder.dart';
import '../../../../core/utils/bidi_text.dart';
import '../../../../shared/widgets/feedback/app_toast.dart';
import '../controllers/conversations_controller.dart';
import '../../../../core/utils/cloudinary_urls.dart';

/// Chat bubble (incoming on graphite, outgoing on cool blue).
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message});
  final TextMessage message;

  @override
  Widget build(BuildContext context) {
    final ch = ChatColors.of(context);
    final t = context.text;
    final incoming = message.incoming;
    final fg = incoming ? ch.text : ch.onBubbleOut;
    return Align(
      alignment: incoming ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: incoming ? ch.bubbleIn : ch.bubbleOut,
            borderRadius: BorderRadiusDirectional.only(
              topStart: const Radius.circular(20),
              topEnd: const Radius.circular(20),
              bottomStart: Radius.circular(incoming ? 6 : 20),
              bottomEnd: Radius.circular(incoming ? 20 : 6),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            Align(alignment: AlignmentDirectional.centerStart, child: ContentText(context.loc(message.text), style: t.body.copyWith(color: fg, height: 1.45))),
            const SizedBox(height: 2),
            NumText(message.time, style: t.caption.copyWith(fontSize: 10, color: fg.withValues(alpha: .6))),
          ]),
        ),
      ),
    );
  }
}

/// A photo sent in the chat; tapping it opens it full screen.
class ChatPhoto extends StatelessWidget {
  const ChatPhoto({super.key, required this.message, this.radius = 20});
  final PhotoMessage message;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final image = chatPhotoImage(message);
    return Align(
      alignment: message.incoming ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Semantics(
        image: true,
        button: true,
        label: '${s.photo} · ${message.time}',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => showChatPhoto(context, image),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            width: MediaQuery.sizeOf(context).width * .56,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: AspectRatio(aspectRatio: 4 / 5, child: Image(image: image, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: ChatColors.of(context).document))),
            ),
          ),
        ),
      ),
    );
  }
}

/// The image of a chat photo: a file from the gallery, one stored with the
/// conversation, or a bundled photo.
ImageProvider chatPhotoImage(PhotoMessage m) => switch (m) {
      PhotoMessage(:final filePath?) => FileImage(File(filePath)),
      PhotoMessage(:final url?) => NetworkImage(CloudinaryUrls.display(url, width: 1080)),
      _ => AssetImage(m.asset!),
    };

/// Full-screen view of a chat photo.
Future<void> showChatPhoto(BuildContext context, ImageProvider image) => showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .92),
      builder: (dialog) => GestureDetector(
        onTap: () => Navigator.of(dialog).pop(),
        child: Stack(children: [
          Positioned.fill(child: InteractiveViewer(child: Center(child: Image(image: image, fit: BoxFit.contain)))),
          PositionedDirectional(
            top: MediaQuery.paddingOf(dialog).top + 8,
            end: 12,
            child: IconButton(
              tooltip: dialog.strings.close,
              onPressed: () => Navigator.of(dialog).pop(),
              icon: const AppIcon(AppIcons.close, color: Colors.white),
            ),
          ),
        ]),
      ),
    );

/// Opens the gallery and sends the chosen photo in conversation [id];
/// explains the problem when the gallery cannot be used.
Future<void> attachChatPhoto(BuildContext context, String id) async {
  final issue = await context.read<ConversationsController>().pickAndSendPhoto(id);
  if (issue != null && context.mounted) AppToast.show(context, context.stringsNow.photoIssue(issue), icon: AppIcons.warn);
}

/// Frame shared by offer, reservation and meeting documents.
class _Doc extends StatelessWidget {
  const _Doc({required this.child, this.outgoing = false, this.dimmed = false, this.fullWidth = false});
  final Widget child;
  final bool outgoing;
  final bool dimmed;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final ch = ChatColors.of(context);
    final w = MediaQuery.sizeOf(context).width;
    return Align(
      alignment: outgoing ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Opacity(
        opacity: dimmed ? .62 : 1,
        child: Container(
          width: fullWidth ? double.infinity : w * .8,
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ch.document,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: outgoing ? ch.partyReadyLine : ch.hairline),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A structured offer: number, status, amount, deadline and actions.
class OfferDocument extends StatelessWidget {
  const OfferDocument({
    super.key,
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
    final ch = ChatColors.of(context);
    final s = context.strings;
    final t = context.text;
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
    final muted = t.caption.copyWith(color: ch.textMuted);
    return _Doc(
      outgoing: !m.incoming,
      dimmed: m.isClosed,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('${s.offer} ${Formatters.catalogue(m.number)} · ${m.time}', style: t.meta.copyWith(color: ch.textMuted))),
          StatusLabel(kind),
        ]),
        const SizedBox(height: AppSpacing.sm),
        Text(who, style: t.small.copyWith(color: ch.textMuted)),
        PriceText.large(m.amount, size: 40, color: ch.text),
        const SizedBox(height: 4),
        Text.rich(TextSpan(style: muted, children: [
          TextSpan(text: '${s.listedAt} '),
          TextSpan(text: Formatters.amount(listing.price), style: t.numOf(muted)),
          const TextSpan(text: ' · '),
          TextSpan(text: '$delta%', style: t.numOf(muted)),
        ])),
        if (m.status == OfferStatus.pending) ...[
          const _Perforation(),
          Row(children: [
            AppIcon(AppIcons.clock, size: 13, color: ch.textMuted),
            const SizedBox(width: 4),
            Text('${s.expiresIn} ', style: muted),
            NumText('${m.expiresInHours} h', style: muted),
            const Spacer(),
            Text(m.incoming ? s.yourMove : s.waitingReply, style: muted),
          ]),
          const SizedBox(height: AppSpacing.sm),
          AppProgressBar(value: m.expiresInHours / 48, color: ch.bubbleOut),
          if (m.incoming) ...[
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              Expanded(child: AppButton.primary(label: s.accept, size: AppButtonSize.compact, expand: true, onPressed: onAccept)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: AppButton.secondary(label: s.counter, size: AppButtonSize.compact, expand: true, onPressed: onCounter)),
            ]),
            AppButton.text(label: s.decline, expand: true, foreground: ch.textMuted, onPressed: onDecline),
          ] else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.text(label: s.withdrawOffer, foreground: ch.textMuted, onPressed: onWithdraw),
            ),
        ],
        if (m.status == OfferStatus.expired) ...[
          const _Perforation(),
          Text(s.offerExpiredBody, style: muted),
          if (canSendNew) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton.secondary(label: s.sendNewOffer, size: AppButtonSize.small, expand: true, onPressed: onNewOffer),
          ],
        ],
      ]),
    );
  }
}

class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: LayoutBuilder(builder: (context, box) {
          final n = (box.maxWidth / 8).floor();
          return Row(children: [
            for (var i = 0; i < n; i++) Container(width: 4, height: 1, margin: const EdgeInsets.only(right: 4), color: ChatColors.of(context).textFaint),
          ]);
        }),
      );
}

/// "Held for you until…" with remaining time and the deal path.
class ReservationDocument extends StatelessWidget {
  const ReservationDocument({super.key, required this.until, required this.stage, this.cancelled = false});

  /// When the hold ends.
  final DateTime until;
  final int stage;
  final bool cancelled;

  @override
  Widget build(BuildContext context) {
    final ch = ChatColors.of(context);
    final s = context.strings;
    final t = context.text;
    final muted = t.caption.copyWith(color: ch.textMuted);
    final hoursLeft = AppClock.hoursUntil(until);
    return _Doc(
      fullWidth: true,
      dimmed: cancelled,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(s.reservation, style: t.meta.copyWith(color: ch.textMuted))),
          StatusLabel(cancelled ? StatusKind.cancelled : StatusKind.reserved),
        ]),
        const SizedBox(height: AppSpacing.sm),
        AccentText(s.heldUntil(s.relativeDayTime(until, AppClock.now())), style: t.productName.copyWith(color: ch.text)),
        const SizedBox(height: AppSpacing.md),
        AppProgressBar(value: (hoursLeft / 48).clamp(0.0, 1.0), color: ch.bubbleOut),
        const SizedBox(height: 4),
        Row(children: [Expanded(child: Text(s.payAtMeeting, style: muted)), NumText('$hoursLeft h', style: muted)]),
        const SizedBox(height: AppSpacing.md),
        StatusPath(stage: stage),
      ]),
    );
  }
}

/// A suggested or agreed meeting place.
class MeetingDocument extends StatelessWidget {
  const MeetingDocument({super.key, required this.meeting, this.onAgree, this.onOther});
  final MeetingMessage meeting;
  final VoidCallback? onAgree;
  final VoidCallback? onOther;

  @override
  Widget build(BuildContext context) {
    final ch = ChatColors.of(context);
    final s = context.strings;
    final t = context.text;
    final places = context.read<ReferenceRepository>().meetingPlaces;
    final pl = places[meeting.placeIndex.clamp(0, places.length - 1)];
    final muted = t.caption.copyWith(color: ch.textMuted);
    return _Doc(
      fullWidth: true,
      dimmed: meeting.status == MeetingStatus.cancelled,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(s.meeting, style: t.meta.copyWith(color: ch.textMuted))),
          StatusLabel(switch (meeting.status) {
            MeetingStatus.agreed => StatusKind.agreed,
            MeetingStatus.pending => StatusKind.pending,
            MeetingStatus.cancelled => StatusKind.cancelled,
          }),
        ]),
        const SizedBox(height: AppSpacing.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const ClipRRect(borderRadius: BorderRadius.all(Radius.circular(14)), child: MapPlaceholder(height: 76, width: 76, zoneSize: 46)),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.loc(pl.name), style: t.small.copyWith(color: ch.text, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Row(children: [
                AppIcon(AppIcons.calendar, size: 12, color: ch.textMuted),
                const SizedBox(width: 4),
                Text(s.dayDateTime(meeting.at), style: muted),
              ]),
              Text('${context.loc(pl.note)} · ${pl.distance}', style: muted),
            ]),
          ),
        ]),
        if (meeting.status == MeetingStatus.pending) ...[
          const SizedBox(height: AppSpacing.md),
          Row(children: [
            Expanded(child: AppButton.primary(label: s.agree, size: AppButtonSize.compact, expand: true, onPressed: onAgree)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: AppButton.secondary(label: s.otherPlace, size: AppButtonSize.compact, expand: true, onPressed: onOther)),
          ]),
        ],
      ]),
    );
  }
}

/// Banner shown in a conversation with someone I blocked.
class BlockedNoticeBanner extends StatelessWidget {
  const BlockedNoticeBanner({super.key, required this.name, required this.onUnblock});
  final String name;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: AppBanner(
        icon: AppIcons.block,
        tone: BannerTone.warning,
        title: s.youBlocked(name),
        body: s.blockedBody,
        actions: [AppButton.text(label: s.unblock, onPressed: onUnblock)],
      ),
    );
  }
}
