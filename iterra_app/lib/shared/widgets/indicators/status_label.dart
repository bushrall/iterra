import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/theme_context.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../data/models/listing.dart';
import '../../../data/models/reservation.dart';

enum StatusKind {
  active,
  reserved,
  sold,
  draft,
  offer,
  pending,
  countered,
  accepted,
  declined,
  expired,
  verified,
  newItem,
  blocked,
  retry,
  retrying,
  agreed,
  cancelled,
  requested,
  confirmed,
  rejected,
  completed;

  static StatusKind ofReservation(ReservationStatus status) => switch (status) {
        ReservationStatus.pending => StatusKind.pending,
        ReservationStatus.confirmed => StatusKind.confirmed,
        ReservationStatus.rejected => StatusKind.rejected,
        ReservationStatus.cancelled => StatusKind.cancelled,
        ReservationStatus.completed => StatusKind.completed,
        ReservationStatus.expired => StatusKind.expired,
      };

  /// The label for a listing's status (Active, Reserved, Sold).
  static StatusKind ofListing(ListingStatus status) => switch (status) {
        ListingStatus.active => StatusKind.active,
        ListingStatus.reserved => StatusKind.reserved,
        ListingStatus.sold => StatusKind.sold,
        ListingStatus.removed => StatusKind.cancelled,
      };
}

enum LabelTone { success, reserved, solid, error, muted, outline, glass }

/// Small status pill ("Active", "Reserved", "Verified"…). Text always
/// states the status, so meaning never depends on colour alone.
class StatusLabel extends StatelessWidget {
  const StatusLabel(this.kind, {super.key});

  final StatusKind kind;

  @override
  Widget build(BuildContext context) {
    final s = context.strings;
    final (text, tone, icon) = switch (kind) {
      StatusKind.active => (s.statusActive, LabelTone.success, null),
      StatusKind.reserved => (s.statusReserved, LabelTone.reserved, null),
      StatusKind.sold => (s.statusSold, LabelTone.muted, null),
      StatusKind.draft => (s.statusDraft, LabelTone.outline, null),
      StatusKind.offer => (s.statusOffer, LabelTone.solid, null),
      StatusKind.pending => (s.statusPending, LabelTone.reserved, null),
      StatusKind.countered => (s.statusCountered, LabelTone.solid, null),
      StatusKind.accepted => (s.statusAccepted, LabelTone.success, null),
      StatusKind.declined => (s.statusDeclined, LabelTone.error, null),
      StatusKind.expired => (s.statusExpired, LabelTone.error, null),
      StatusKind.verified => (s.statusVerified, LabelTone.success, AppIcons.check),
      StatusKind.newItem => (s.statusNew, LabelTone.solid, null),
      StatusKind.blocked => (s.statusBlocked, LabelTone.error, AppIcons.block),
      StatusKind.retry => (s.statusRetry, LabelTone.error, null),
      StatusKind.retrying => (s.statusRetrying, LabelTone.outline, null),
      StatusKind.agreed => (s.statusAgreed, LabelTone.success, null),
      StatusKind.cancelled => (s.statusCancelled, LabelTone.muted, null),
      StatusKind.requested => (s.statusRequested, LabelTone.reserved, null),
      StatusKind.confirmed => (s.statusConfirmed, LabelTone.success, null),
      StatusKind.rejected => (s.statusRejected, LabelTone.error, null),
      StatusKind.completed => (s.statusCompleted, LabelTone.muted, null),
    };
    return TagLabel(text: text, tone: tone, icon: icon);
  }
}

/// Generic pill label with a tone; used by [StatusLabel] and for custom tags.
class TagLabel extends StatelessWidget {
  const TagLabel({super.key, required this.text, this.tone = LabelTone.muted, this.icon, this.height = AppDimensions.labelHeight, this.numeric = false});

  final String text;
  final LabelTone tone;
  final AppIcons? icon;
  final double height;
  final bool numeric;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, border) = switch (tone) {
      LabelTone.success => (c.successBg, c.success, null),
      LabelTone.reserved => (c.reservedBg, c.reserved, null),
      LabelTone.solid => (c.offerBg, c.offer, null),
      LabelTone.error => (c.errorBg, c.error, null),
      LabelTone.muted => (c.surface3, c.textSecondary, null),
      LabelTone.outline => (Colors.transparent, c.textSecondary, c.line3),
      LabelTone.glass => (c.glass, c.onGlass, null),
    };
    final style = context.text.label.copyWith(color: fg);
    return Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height > 24 ? 12 : 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.pillAll,
        border: border == null ? null : Border.all(color: border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[AppIcon(icon!, size: 12, color: fg, strokeWidth: 1.8), const SizedBox(width: 5)],
        Text(text, style: numeric ? context.text.numOf(style, weight: FontWeight.w800) : style),
      ]),
    );
  }
}
