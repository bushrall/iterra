import '../mock/mock_conversations.dart';
import '../models/conversation.dart';

/// Conversations and their messages (in memory, mutable).
class ConversationRepository {
  ConversationRepository()
      : conversations = buildMockConversations(),
        messages = buildMockMessages();

  /// Starts empty: the live app fills it from the backend.
  ConversationRepository.empty()
      : conversations = [],
        messages = {};

  final List<Conversation> conversations;
  final Map<String, List<ChatMessage>> messages;

  Conversation? byId(String id) {
    for (final c in conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  Conversation? buyingThreadFor(String listingId) {
    for (final c in conversations) {
      if (c.listingId == listingId && c.role == ConversationRole.buying) return c;
    }
    return null;
  }

  List<ChatMessage> messagesOf(String id) => messages.putIfAbsent(id, () => []);

  void insertConversation(Conversation c) => conversations.insert(0, c);
}
