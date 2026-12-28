import '../../../core/l10n/localized_text.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/conversation.dart';
import '../../../data/remote/deal_dto.dart';
import 'chat_texts.dart';

/// Turns what the backend says about a conversation into the models the
/// chat screens draw, from the point of view of account [me].
class ConversationMapper {
  const ConversationMapper(this.dto, this.me);

  final ConversationDto dto;
  final int me;

  bool get buying => dto.buyerId == me;
  String get _otherName => dto.other.displayName.split(' ').first;
  bool _mine(MessageDto m) => m.senderId == me;

  /// Where the deal stands, for the label in the inbox.
  DealState get state {
    if (dto.blockedByMe) return DealState.blocked;
    if (dto.completedHandoverId != null || dto.listing.status.name == 'sold') return DealState.completed;
    if (dto.activeReservation != null) return DealState.reserved;
    if (dto.pendingReservation != null) return DealState.requested;
    final last = dto.offers.isEmpty ? null : dto.offers.reduce((a, b) => a.id > b.id ? a : b);
    return switch (last?.status) {
      'pending' => last!.counterToId == null ? DealState.offer : DealState.countered,
      'expired' => DealState.expired,
      _ => DealState.active,
    };
  }

  /// The line under the person's name in the inbox.
  LocalizedText get preview {
    if (dto.blockedByMe) return ChatTexts.blocked;
    final m = dto.lastMessage;
    if (m == null) return ChatTexts.newConversation;
    if (m.deletedAt != null) return ChatTexts.messageDeleted;
    return switch (m.kind) {
      'text' => LocalizedText.all(m.body),
      'photo' => ChatTexts.photoSent,
      'offer' => switch (_offer(m.offerId)) {
          final o? => (o.counterToId != null ? ChatTexts.counteroffer : (_mine(m) ? ChatTexts.yourOffer : ChatTexts.theirOffer))
              .withSuffix(' · ${Formatters.amount(o.amount)}'),
          null => ChatTexts.theirOffer,
        },
      // The seller's answer, when there is one, is the message after it.
      'reservation' => switch (dto.reservations.where((r) => r.id == m.reservationId).firstOrNull) {
          final r? when r.quantity > 1 || r.variant != null => _requested(r),
          _ => ChatTexts.reservationRequested,
        },
      'meeting' => ChatTexts.meetingSuggested,
      _ => ChatTexts.event(m.event ?? '', mine: _mine(m), name: _otherName) ?? ChatTexts.newConversation,
    };
  }

  /// "Reservation requested · M · Black · 2".
  static LocalizedText _requested(ReservationDto r) {
    final v = r.variant?.label;
    final count = r.quantity > 1 ? ' · ${r.quantity}' : '';
    const t = ChatTexts.reservationRequested;
    String line(String text, String? variant) => variant == null ? '$text$count' : '$text · $variant$count';
    return LocalizedText(line(t.en, v?.en), line(t.fr, v?.fr), line(t.ar, v?.ar));
  }

  /// "14:05" today, "21.12" before.
  String get time => _when(dto.lastMessage?.createdAt ?? dto.updatedAt);

  static String _when(DateTime at) {
    final d = at.toLocal();
    final now = AppClock.now();
    return d.year == now.year && d.month == now.month && d.day == now.day ? Formatters.clock(d) : Formatters.dayMonth(d);
  }

  OfferDto? _offer(int? id) => dto.offers.where((o) => o.id == id).firstOrNull;

  /// The conversation as drawn: day headings, messages, documents, notes.
  List<ChatMessage> messages(Iterable<MessageDto> history, {required bool complete, Iterable<ChatMessage> outbox = const []}) {
    final out = <ChatMessage>[if (complete) const SystemNote(ChatTexts.safetyNote)];
    DateTime? day;
    for (final m in history) {
      final at = m.createdAt.toLocal();
      final d = DateTime(at.year, at.month, at.day);
      if (d != day) {
        day = d;
        out.add(DaySeparator(_dayLabel(d)));
      }
      final entry = _entry(m, Formatters.clock(at));
      if (entry != null) out.add(entry);
    }
    return out
      ..addAll(outbox)
      ..addAll([if (dto.blockedByMe) const BlockedNotice()]);
  }

  static LocalizedText _dayLabel(DateTime d) {
    final now = AppClock.now();
    // Noon to noon, so a clock change never moves the day.
    final days = DateTime(now.year, now.month, now.day, 12).difference(DateTime(d.year, d.month, d.day, 12)).inHours / 24;
    return switch (days.round()) {
      0 => ChatTexts.today,
      1 => ChatTexts.yesterday,
      _ => LocalizedText.all(Formatters.date(d)),
    };
  }

  ChatMessage? _entry(MessageDto m, String time) {
    final incoming = !_mine(m);
    final delivery = m.id <= dto.otherReadId ? Delivery.read : Delivery.sent;
    if (m.deletedAt != null) return DeletedMessage(incoming: incoming, time: time, serverId: m.id);
    switch (m.kind) {
      case 'text':
        return TextMessage(
          incoming: incoming,
          text: LocalizedText.all(m.body),
          time: time,
          delivery: delivery,
          serverId: m.id,
          edited: m.editedAt != null,
          editableUntil: m.editableUntil?.toLocal(),
          deletableUntil: m.deletableUntil?.toLocal(),
        );
      case 'photo':
        final url = m.imageUrl;
        if (url == null || !url.startsWith('https://')) return null;
        return PhotoMessage(
            incoming: incoming, time: time, url: url, delivery: delivery, serverId: m.id, deletableUntil: m.deletableUntil?.toLocal());
      case 'offer':
        final o = _offer(m.offerId);
        if (o == null) return null;
        return OfferMessage(
          incoming: o.senderId != me,
          amount: o.amount,
          number: o.id,
          status: switch (o.status) {
            'pending' => OfferStatus.pending,
            'accepted' => OfferStatus.accepted,
            'countered' => OfferStatus.countered,
            'expired' => OfferStatus.expired,
            // A withdrawn offer is closed too; the note below it says why.
            _ => OfferStatus.declined,
          },
          time: time,
          isCounter: o.counterToId != null,
          serverId: o.id,
          expiresAt: o.expiresAt.toLocal(),
        );
      case 'reservation':
        final r = dto.reservations.where((r) => r.id == m.reservationId).firstOrNull;
        if (r == null) return null;
        return ReservationMessage(until: r.expiresAt.toLocal(), status: r.state, serverId: r.id, quantity: r.quantity, price: r.price, variant: r.variant);
      case 'meeting':
        final p = dto.meetings.where((p) => p.id == m.meetingId).firstOrNull;
        if (p == null) return null;
        return MeetingMessage(
          place: p.place,
          at: p.startsAt.toLocal(),
          incoming: p.proposerId != me,
          serverId: p.id,
          status: switch (p.status) {
            'agreed' => MeetingStatus.agreed,
            'pending' => MeetingStatus.pending,
            _ => MeetingStatus.cancelled,
          },
        );
      default:
        final text = ChatTexts.event(m.event ?? '', mine: !incoming, name: _otherName);
        if (text == null) return null;
        return SystemNote(text, amount: m.event == 'offer_accepted' ? _offer(m.offerId)?.amount : null);
    }
  }
}
