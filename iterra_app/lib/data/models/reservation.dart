import '../../core/utils/app_clock.dart';
import 'variant.dart';

/// Where a reservation stands. Only the seller confirms one.
enum ReservationStatus {
  /// Asked for by the buyer, not answered by the seller.
  pending,
  confirmed,
  rejected,
  cancelled,
  completed,
  expired;

  bool get isOpen => this == pending || this == confirmed;

  /// Closed without a sale.
  bool get isOver => this == rejected || this == cancelled || this == expired;
}

/// An item a buyer asked for, and the seller holds once they accept.
/// Seen by the buyer (my reservations) and the seller (requests to answer).
class Reservation {
  const Reservation({
    required this.listingId,
    required this.conversationId,
    required this.heldUntil,
    required this.code,
    this.meetingAgreed = false,
    this.status = ReservationStatus.confirmed,
    this.price,
    this.serverId,
    this.buyerId,
    this.requestedAt,
    this.closedByMe = false,
    this.quantity = 1,
    this.variant,
  });

  final String listingId;
  final String conversationId;

  /// Pending: when the request lapses. Confirmed: when the hold ends.
  final DateTime heldUntil;

  /// Reference shown on the reservation sheet ("R-0418").
  final String code;
  final bool meetingAgreed;
  final ReservationStatus status;

  /// The agreed price of all the units; null means the listed price.
  final int? price;
  final int quantity;

  /// The size and color that was chosen.
  final VariantChoice? variant;
  final int? serverId;

  /// Who asked for it, when I am the seller.
  final String? buyerId;
  final DateTime? requestedAt;

  /// It was cancelled, and I did it.
  final bool closedByMe;

  bool get expired => status == ReservationStatus.expired;

  /// Hours left on the hold, counted from now.
  int get hoursLeft => status.isOpen ? AppClock.hoursUntil(heldUntil) : 0;

  Reservation copyWith({bool? meetingAgreed}) => Reservation(
        listingId: listingId,
        conversationId: conversationId,
        heldUntil: heldUntil,
        code: code,
        meetingAgreed: meetingAgreed ?? this.meetingAgreed,
        status: status,
        price: price,
        serverId: serverId,
        buyerId: buyerId,
        requestedAt: requestedAt,
        closedByMe: closedByMe,
        quantity: quantity,
        variant: variant,
      );
}
