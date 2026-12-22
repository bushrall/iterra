import '../../core/l10n/localized_text.dart';
import '../models/conversation.dart';
import 'mock_activity.dart';

/// Inbox threads. Built by a function so every app start gets fresh,
/// mutable copies (conversations change as you chat).
List<Conversation> buildMockConversations() => [
      Conversation(
        id: 'c1',
        userId: 'u1',
        listingId: 'l01',
        role: ConversationRole.buying,
        lastMessage: const LocalizedText('Counteroffer · 8 000 DZD', 'Contre-offre · 8 000 DA', 'عرض مضاد · 8 000 دج'),
        time: '21:04',
        unread: 1,
        state: DealState.countered,
      ),
      Conversation(
        id: 'c2',
        userId: 'u2',
        listingId: 'l05',
        role: ConversationRole.buying,
        lastMessage: const LocalizedText('Meet 17:00, Place des Martyrs', 'RDV 17 h, place des Martyrs', 'نلتقي 17:00، ساحة الشهداء'),
        time: '18:22',
        state: DealState.reserved,
      ),
      Conversation(
        id: 'c3',
        userId: 'u11',
        listingId: 'l21',
        role: ConversationRole.buying,
        lastMessage: const LocalizedText('Thanks, see you tomorrow!', 'Merci, à demain !', 'شكرًا، إلى الغد!'),
        time: '16:10',
        state: DealState.reserved,
      ),
      Conversation(
        id: 'c4',
        userId: 'u8',
        listingId: 'l13',
        role: ConversationRole.selling,
        lastMessage: const LocalizedText('Is 1 600 negotiable?', '1 600, c’est négociable ?', 'هل 1600 قابل للتفاوض؟'),
        time: '14:51',
        unread: 2,
        state: DealState.offer,
      ),
      Conversation(
        id: 'c5',
        userId: 'u6',
        listingId: 'l19',
        role: ConversationRole.selling,
        lastMessage: const LocalizedText('Offer expired', 'Offre expirée', 'انتهى العرض'),
        time: 'Mon',
        state: DealState.expired,
      ),
      Conversation(
        id: 'c6',
        userId: 'u10',
        listingId: 'l27',
        role: ConversationRole.selling,
        lastMessage: const LocalizedText('You blocked this person', 'Tu as bloqué cette personne', 'لقد حظرت هذا الشخص'),
        time: '28.11',
        state: DealState.blocked,
      ),
    ];

const _yesterday = LocalizedText('Yesterday', 'Hier', 'أمس');
const _today = LocalizedText('Today', 'Aujourd’hui', 'اليوم');

/// Message history of each conversation.
Map<String, List<ChatMessage>> buildMockMessages() => {
      'c1': [
        const DaySeparator(_yesterday),
        const TextMessage(
          incoming: false,
          text: LocalizedText('Hello! Is it still available? Does the M run large?', 'Bonjour ! Toujours dispo ? Le M taille grand ?',
              'مرحبًا! هل ما زال متوفرًا؟ هل مقاس M واسع؟'),
          time: '20:41',
        ),
        const TextMessage(
          incoming: true,
          text: LocalizedText('Yes, slightly. Chest is 56 cm flat.', 'Oui, un peu. Poitrine 56 cm à plat.', 'نعم قليلًا. الصدر 56 سم.'),
          time: '20:48',
        ),
        OfferMessage(incoming: false, amount: 7500, number: 417, status: OfferStatus.countered, time: '20:52'),
        const DaySeparator(_today),
        OfferMessage(
            incoming: true, amount: 8000, number: 418, status: OfferStatus.pending, time: '21:04', expiresInHours: 23, isCounter: true),
      ],
      'c2': [
        const SystemNote(LocalizedText('Offer accepted', 'Offre acceptée', 'تم قبول العرض'), amount: 3200),
        ReservationMessage(until: mockHoldC2),
        MeetingMessage(placeIndex: 0, at: mockMeetingC2, status: MeetingStatus.agreed),
        const TextMessage(
          incoming: true,
          text: LocalizedText('See you at 17:00, I’ll be by the metro exit.', 'À 17 h, je serai à la sortie du métro.',
              'نلتقي 17:00، سأكون عند مخرج المترو.'),
          time: '18:22',
        ),
      ],
      'c3': [
        ReservationMessage(until: mockHoldC3),
        const TextMessage(
            incoming: true, text: LocalizedText('Thanks, see you tomorrow!', 'Merci, à demain !', 'شكرًا، إلى الغد!'), time: '16:10'),
      ],
      'c4': [
        const TextMessage(
          incoming: true,
          text: LocalizedText('Hello, is 1 600 negotiable?', 'Bonjour, 1 600 négociable ?', 'مرحبًا، هل 1600 قابل للتفاوض؟'),
          time: '14:49',
        ),
        OfferMessage(incoming: true, amount: 1500, number: 421, status: OfferStatus.pending, time: '14:51', expiresInHours: 47),
      ],
      'c5': [
        OfferMessage(incoming: true, amount: 1700, number: 402, status: OfferStatus.expired, time: 'Mon'),
        const SystemNote(LocalizedText('Offer expired after 48 h', 'Offre expirée après 48 h', 'انتهى العرض بعد 48 ساعة')),
      ],
      'c6': [
        const TextMessage(incoming: true, text: LocalizedText.all('…'), time: '28.11'),
        const BlockedNotice(),
      ],
    };

/// People the signed-in user has blocked.
const mockBlockedUserIds = ['u10'];
