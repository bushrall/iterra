import 'variant.dart';
import '../../core/l10n/localized_text.dart';
import '../../core/utils/app_clock.dart';
import 'reservation.dart';

enum ConversationRole { buying, selling }

/// Where the deal stands, shown as a label in the inbox.
/// [requested]: the buyer asked for the item and the seller has not answered.
enum DealState { active, offer, countered, requested, reserved, expired, blocked, completed }

/// A chat thread about one listing.
class Conversation {
  Conversation({
    required this.id,
    required this.userId,
    required this.listingId,
    required this.role,
    required this.lastMessage,
    required this.time,
    this.unread = 0,
    this.state = DealState.active,
    this.pinned = false,
    this.flagged = false,
  });

  final String id;
  final String userId;
  final String listingId;
  final ConversationRole role;
  LocalizedText lastMessage;
  String time;
  int unread;
  DealState state;

  /// How I organise my inbox; the other person never knows.
  bool pinned;
  bool flagged;
}

enum OfferStatus { pending, countered, accepted, declined, expired }

/// A cancelled meeting belonged to a reservation that was cancelled.
enum MeetingStatus { pending, agreed, cancelled }

/// How far a message of mine got.
enum Delivery { sending, failed, sent, read }

/// Everything that can appear in a conversation.
sealed class ChatMessage {
  const ChatMessage();
}

class DaySeparator extends ChatMessage {
  const DaySeparator(this.label);
  final LocalizedText label;
}

class SystemNote extends ChatMessage {
  const SystemNote(this.text, {this.amount});
  final LocalizedText text;

  /// Optional amount appended to the note ("Offer accepted · 3 200 DZD").
  final int? amount;
}

class TextMessage extends ChatMessage {
  const TextMessage({
    required this.incoming,
    required this.text,
    required this.time,
    this.delivery = Delivery.sent,
    this.clientId,
    this.serverId,
    this.edited = false,
    this.editableUntil,
    this.deletableUntil,
  });
  final bool incoming;
  final LocalizedText text;
  final String time;
  final Delivery delivery;

  /// Set on a message that is not on the server yet (see [Delivery]).
  final String? clientId;

  /// Number of the message on the backend, null before it arrived there.
  final int? serverId;
  final bool edited;

  /// Until when its author may still change it, or delete it for everyone.
  final DateTime? editableUntil;
  final DateTime? deletableUntil;
}

/// What is left of a message its author deleted for everyone.
class DeletedMessage extends ChatMessage {
  const DeletedMessage({required this.incoming, required this.time, required this.serverId});
  final bool incoming;
  final String time;
  final int serverId;
}

/// A structured offer: a document with a number, a status and a deadline.
class OfferMessage extends ChatMessage {
  OfferMessage({
    required this.incoming,
    required this.amount,
    required this.number,
    required this.status,
    required this.time,
    this.expiresInHours = 48,
    this.isCounter = false,
    this.serverId,
    this.expiresAt,
  });

  final bool incoming;
  final int amount;
  final int number;
  OfferStatus status;
  final String time;
  final int expiresInHours;
  final bool isCounter;

  /// Number of the offer on the backend; null in the demo.
  final int? serverId;
  final DateTime? expiresAt;

  /// Whole hours left to answer.
  int get hoursLeft => expiresAt == null ? expiresInHours : AppClock.hoursUntil(expiresAt!);

  bool get isClosed => status == OfferStatus.countered || status == OfferStatus.declined || status == OfferStatus.expired;
}

class ReservationMessage extends ChatMessage {
  ReservationMessage({required this.until, this.status = ReservationStatus.confirmed, this.serverId, this.quantity = 1, this.price, this.variant});

  final int quantity;
  final VariantChoice? variant;

  /// For all the units; null in the demo.
  final int? price;

  ReservationStatus status;

  /// Number of the reservation on the backend; null in the demo.
  final int? serverId;

  /// Waiting for the seller: when the request lapses. Confirmed: when the
  /// hold ends.
  final DateTime until;

  /// Hours left on the hold, counted from now.
  int get hoursLeft => AppClock.hoursUntil(until);

  /// Over without a sale; the document stays in the history, dimmed.
  bool get cancelled => status.isOver;
}

class MeetingMessage extends ChatMessage {
  MeetingMessage({this.placeIndex = 0, required this.at, required this.status, this.place, this.incoming = true, this.serverId});

  /// One of the suggested places (demo), used when [place] is null.
  final int placeIndex;

  /// The place as written by the person who suggested it.
  final String? place;

  /// Suggested by the other person: mine to answer.
  final bool incoming;
  final int? serverId;

  /// Day and time of the meeting.
  final DateTime at;
  MeetingStatus status;
}

/// A photo sent in the chat (a detail, a label, a defect). [filePath] is
/// a photo picked from the phone's gallery; [url] one stored by the backend;
/// [asset] a bundled photo (demo data and the simulated gallery of tests).
class PhotoMessage extends ChatMessage {
  const PhotoMessage({
    required this.incoming,
    required this.time,
    this.filePath,
    this.asset,
    this.url,
    this.delivery = Delivery.sent,
    this.clientId,
    this.serverId,
    this.deletableUntil,
  }) : assert(filePath != null || asset != null || url != null);
  final bool incoming;
  final String time;
  final String? filePath;
  final String? asset;
  final String? url;
  final Delivery delivery;
  final String? clientId;
  final int? serverId;
  final DateTime? deletableUntil;
}

class BlockedNotice extends ChatMessage {
  const BlockedNotice();
}
