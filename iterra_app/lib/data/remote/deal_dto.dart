import '../models/reservation.dart';
import '../models/variant.dart';
import 'account_dto.dart';
import 'json_fields.dart';
import 'listing_dto.dart';

/// JSON shapes of the chat and of the deals made in it.

class MessageDto {
  const MessageDto({
    required this.id,
    required this.senderId,
    required this.kind,
    required this.body,
    required this.imageUrl,
    required this.event,
    required this.offerId,
    required this.reservationId,
    required this.meetingId,
    required this.clientId,
    required this.createdAt,
    this.editedAt,
    this.deletedAt,
    this.editableUntil,
    this.deletableUntil,
  });

  factory MessageDto.fromJson(Map<String, dynamic> json) => MessageDto(
        id: json.read<int>('id'),
        senderId: json.read<int?>('sender_id'),
        kind: json.read<String>('kind'),
        body: json.read<String>('body'),
        imageUrl: json.read<String?>('image_url'),
        event: json.read<String?>('event'),
        offerId: json.read<int?>('offer_id'),
        reservationId: json.read<int?>('reservation_id'),
        meetingId: json.read<int?>('meeting_id'),
        clientId: json.read<String?>('client_id'),
        createdAt: json.date('created_at'),
        editedAt: json.dateOrNull('edited_at'),
        deletedAt: json.dateOrNull('deleted_at'),
        editableUntil: json.dateOrNull('editable_until'),
        deletableUntil: json.dateOrNull('deletable_until'),
      );

  final int id;
  final int? senderId;

  /// text, photo, offer, reservation, meeting or event.
  final String kind;
  final String body;
  final String? imageUrl;
  final String? event;
  final int? offerId;
  final int? reservationId;
  final int? meetingId;
  final String? clientId;
  final DateTime createdAt;
  final DateTime? editedAt;

  /// Deleted for everyone: nothing is left of the content.
  final DateTime? deletedAt;

  /// Only on my own messages, while the server still accepts the change.
  final DateTime? editableUntil;
  final DateTime? deletableUntil;
}

class OfferDto {
  const OfferDto({
    required this.id,
    required this.senderId,
    required this.amount,
    required this.status,
    required this.counterToId,
    required this.expiresAt,
  });

  factory OfferDto.fromJson(Map<String, dynamic> json) => OfferDto(
        id: json.read<int>('id'),
        senderId: json.read<int>('sender_id'),
        amount: json.read<int>('amount'),
        status: json.read<String>('status'),
        counterToId: json.read<int?>('counter_to_id'),
        expiresAt: json.date('expires_at'),
      );

  final int id;
  final int senderId;
  final int amount;

  /// pending, accepted, declined, withdrawn, countered or expired.
  final String status;
  final int? counterToId;
  final DateTime expiresAt;
}

class ReservationDto {
  const ReservationDto({
    required this.id,
    required this.conversationId,
    required this.listingId,
    required this.buyerId,
    required this.price,
    required this.status,
    required this.expiresAt,
    this.createdAt,
    this.cancelledById,
    this.listing,
    this.meeting,
    this.buyer,
    this.quantity = 1,
    this.variant,
  });

  factory ReservationDto.fromJson(Map<String, dynamic> json) {
    final listing = json.objectOrNull('listing');
    final meeting = json.objectOrNull('meeting');
    final buyer = json.objectOrNull('buyer');
    return ReservationDto(
      id: json.read<int>('id'),
      conversationId: json.read<int>('conversation_id'),
      listingId: json.read<int>('listing_id'),
      buyerId: json.read<int>('buyer_id'),
      price: json.read<int>('price'),
      status: json.read<String>('status'),
      expiresAt: json.date('expires_at'),
      createdAt: json.dateOrNull('created_at'),
      cancelledById: json.read<int?>('cancelled_by_id'),
      listing: listing == null ? null : ListingDto.fromJson(listing),
      meeting: meeting == null ? null : MeetingDto.fromJson(meeting),
      buyer: buyer == null ? null : PublicUserDto.fromJson(buyer),
      quantity: json.read<int?>('quantity') ?? 1,
      variant: ListingDto.choiceOrNull(json['variant']),
    );
  }

  final int id;
  final int conversationId;
  final int listingId;
  final int buyerId;

  /// For all the units.
  final int price;
  final int quantity;
  final VariantChoice? variant;

  /// pending (waiting for the seller), active (confirmed), rejected,
  /// completed, cancelled or expired.
  final String status;
  final DateTime expiresAt;
  final DateTime? createdAt;
  final int? cancelledById;

  /// Only in `GET /me/reservations` and `/me/reservation-requests`.
  final ListingDto? listing;
  final MeetingDto? meeting;

  /// Only in `GET /me/reservation-requests`.
  final PublicUserDto? buyer;

  ReservationStatus get state => switch (status) {
        'pending' => ReservationStatus.pending,
        'active' => ReservationStatus.confirmed,
        'rejected' => ReservationStatus.rejected,
        'completed' => ReservationStatus.completed,
        'expired' => ReservationStatus.expired,
        _ => ReservationStatus.cancelled,
      };
}

class MeetingDto {
  const MeetingDto({
    required this.id,
    required this.reservationId,
    required this.proposerId,
    required this.place,
    required this.startsAt,
    required this.status,
  });

  factory MeetingDto.fromJson(Map<String, dynamic> json) => MeetingDto(
        id: json.read<int>('id'),
        reservationId: json.read<int>('reservation_id'),
        proposerId: json.read<int>('proposer_id'),
        place: json.read<String>('place'),
        startsAt: json.date('starts_at'),
        status: json.read<String>('status'),
      );

  final int id;
  final int reservationId;
  final int proposerId;
  final String place;
  final DateTime startsAt;

  /// pending, agreed, declined, replaced or cancelled.
  final String status;
}

/// The one-time code, given only to the person who asked for it.
class HandoverCodeDto {
  const HandoverCodeDto({required this.code, required this.expiresAt, required this.attempts});

  factory HandoverCodeDto.fromJson(Map<String, dynamic> json) =>
      HandoverCodeDto(code: json.read<String>('code'), expiresAt: json.date('expires_at'), attempts: json.read<int>('attempts'));

  final String code;
  final DateTime expiresAt;
  final int attempts;
}

class ConversationDto {
  const ConversationDto({
    required this.id,
    required this.listing,
    required this.buyerId,
    required this.other,
    required this.unreadCount,
    required this.otherReadId,
    required this.lastMessage,
    required this.updatedAt,
    required this.blockedByMe,
    required this.offers,
    required this.reservations,
    required this.meetings,
    required this.agreedPrice,
    required this.completedHandoverId,
    required this.reviewedByMe,
    this.pinned = false,
    this.flagged = false,
    this.revision = 0,
  });

  factory ConversationDto.fromJson(Map<String, dynamic> json) {
    final last = json.objectOrNull('last_message');
    return ConversationDto(
      id: json.read<int>('id'),
      listing: ListingDto.fromJson(json.object('listing')),
      buyerId: json.read<int>('buyer_id'),
      other: PublicUserDto.fromJson(json.object('other')),
      unreadCount: json.read<int>('unread_count'),
      otherReadId: json.read<int>('other_read_id'),
      lastMessage: last == null ? null : MessageDto.fromJson(last),
      updatedAt: json.date('updated_at'),
      blockedByMe: json.read<bool>('blocked_by_me'),
      offers: json.list('offers', OfferDto.fromJson),
      reservations: json.list('reservations', ReservationDto.fromJson),
      meetings: json.list('meetings', MeetingDto.fromJson),
      agreedPrice: json.read<int?>('agreed_price'),
      completedHandoverId: json.read<int?>('completed_handover_id'),
      reviewedByMe: json.read<bool>('reviewed_by_me'),
      pinned: json.read<bool?>('pinned') ?? false,
      flagged: json.read<bool?>('flagged') ?? false,
      revision: json.read<int?>('revision') ?? 0,
    );
  }

  final int id;
  final ListingDto listing;
  final int buyerId;
  final PublicUserDto other;
  final int unreadCount;

  /// The last message the other person has read.
  final int otherReadId;
  final MessageDto? lastMessage;
  final DateTime updatedAt;
  final bool blockedByMe;
  final List<OfferDto> offers;
  final List<ReservationDto> reservations;
  final List<MeetingDto> meetings;
  final int? agreedPrice;
  final int? completedHandoverId;
  final bool reviewedByMe;

  final bool pinned;
  final bool flagged;

  /// Grows with every edited or deleted message.
  final int revision;

  ReservationDto? get activeReservation => reservations.where((r) => r.status == 'active').firstOrNull;

  /// The buyer's request, while the seller has not answered.
  ReservationDto? get pendingReservation => reservations.where((r) => r.status == 'pending').firstOrNull;
}

/// What every chat action answers: the deal as it now stands, and messages.
class SnapshotDto {
  const SnapshotDto({required this.conversation, required this.messages, required this.hasOlder, this.changed = const []});

  factory SnapshotDto.fromJson(Map<String, dynamic> json) => SnapshotDto(
        conversation: ConversationDto.fromJson(json.object('conversation')),
        messages: json.list('messages', MessageDto.fromJson),
        hasOlder: json.read<bool>('has_older'),
        changed: json['changed'] == null ? const [] : json.list('changed', MessageDto.fromJson),
      );

  final ConversationDto conversation;
  final List<MessageDto> messages;
  final bool hasOlder;

  /// Messages edited or deleted since the revision that was asked for.
  final List<MessageDto> changed;
}

/// A completed sale or purchase.
class HandoverDto {
  const HandoverDto({
    required this.id,
    required this.conversationId,
    required this.listing,
    required this.buyer,
    required this.seller,
    required this.price,
    required this.completedAt,
    required this.reviewedByMe,
    this.quantity = 1,
    this.variant,
  });

  factory HandoverDto.fromJson(Map<String, dynamic> json) => HandoverDto(
        id: json.read<int>('id'),
        conversationId: json.read<int>('conversation_id'),
        listing: ListingDto.fromJson(json.object('listing')),
        buyer: PublicUserDto.fromJson(json.object('buyer')),
        seller: PublicUserDto.fromJson(json.object('seller')),
        price: json.read<int>('price'),
        completedAt: json.date('completed_at'),
        reviewedByMe: json.read<bool>('reviewed_by_me'),
        quantity: json.read<int?>('quantity') ?? 1,
        variant: ListingDto.choiceOrNull(json['variant']),
      );

  final int id;
  final int conversationId;
  final ListingDto listing;
  final PublicUserDto buyer;
  final PublicUserDto seller;

  /// For all the units.
  final int price;
  final int quantity;
  final VariantChoice? variant;
  final DateTime completedAt;
  final bool reviewedByMe;
}

class ReviewDto {
  const ReviewDto({
    required this.handoverId,
    required this.author,
    required this.subjectId,
    required this.rating,
    required this.comment,
    required this.itemTitle,
    required this.createdAt,
  });

  factory ReviewDto.fromJson(Map<String, dynamic> json) => ReviewDto(
        handoverId: json.read<int>('handover_id'),
        author: PublicUserDto.fromJson(json.object('author')),
        subjectId: json.read<int>('subject_id'),
        rating: json.read<int>('rating'),
        comment: json.read<String>('comment'),
        itemTitle: json.read<String>('item_title'),
        createdAt: json.date('created_at'),
      );

  final int handoverId;
  final PublicUserDto author;
  final int subjectId;
  final int rating;
  final String comment;
  final String itemTitle;
  final DateTime createdAt;
}

class NotificationDto {
  const NotificationDto({
    required this.id,
    required this.kind,
    required this.listingId,
    required this.conversationId,
    required this.handoverId,
    required this.params,
    required this.createdAt,
    required this.unread,
  });

  factory NotificationDto.fromJson(Map<String, dynamic> json) => NotificationDto(
        id: json.read<int>('id'),
        kind: json.read<String>('kind'),
        listingId: json.read<int?>('listing_id'),
        conversationId: json.read<int?>('conversation_id'),
        handoverId: json.read<int?>('handover_id'),
        params: json.object('params'),
        createdAt: json.date('created_at'),
        unread: json['read_at'] == null,
      );

  final int id;
  final String kind;
  final int? listingId;
  final int? conversationId;
  final int? handoverId;
  final Map<String, dynamic> params;
  final DateTime createdAt;
  final bool unread;
}

class ReportDto {
  const ReportDto({
    required this.id,
    required this.target,
    required this.reason,
    required this.listingId,
    required this.userId,
    required this.details,
    required this.createdAt,
    this.status = 'submitted',
    this.alreadyReported = false,
  });

  factory ReportDto.fromJson(Map<String, dynamic> json) => ReportDto(
        id: json.read<int>('id'),
        target: json.read<String>('target'),
        reason: json.read<String>('reason'),
        listingId: json.read<int?>('listing_id'),
        userId: json.read<int?>('user_id'),
        details: json.read<String>('details'),
        createdAt: json.date('created_at'),
        status: json.read<String?>('status') ?? 'submitted',
        alreadyReported: json.read<bool?>('already_reported') ?? false,
      );

  final int id;
  final String target;
  final String reason;
  final int? listingId;
  final int? userId;
  final String details;
  final DateTime createdAt;

  /// submitted, under_review, action_required, resolved or dismissed.
  final String status;

  /// Sending it again returned the report that is still open.
  final bool alreadyReported;
}
