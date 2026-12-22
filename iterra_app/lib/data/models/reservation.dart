import '../../core/utils/app_clock.dart';

/// An item held for me (as buyer) until a deadline.
class Reservation {
  const Reservation({
    required this.listingId,
    required this.conversationId,
    required this.heldUntil,
    required this.code,
    this.meetingAgreed = false,
    this.expired = false,
    this.price,
    this.serverId,
  });

  final String listingId;
  final String conversationId;

  /// When the hold ends.
  final DateTime heldUntil;

  /// Reference shown on the reservation sheet ("R-0418").
  final String code;
  final bool meetingAgreed;
  final bool expired;

  /// The agreed price; null means the listed price.
  final int? price;
  final int? serverId;

  /// Hours left on the hold, counted from now.
  int get hoursLeft => expired ? 0 : AppClock.hoursUntil(heldUntil);

  Reservation copyWith({bool? meetingAgreed}) => Reservation(
        listingId: listingId,
        conversationId: conversationId,
        heldUntil: heldUntil,
        code: code,
        meetingAgreed: meetingAgreed ?? this.meetingAgreed,
        expired: expired,
        price: price,
        serverId: serverId,
      );
}
