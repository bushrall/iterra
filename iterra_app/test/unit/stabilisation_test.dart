import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/mock/mock_activity.dart';
import 'package:iterra/data/mock/mock_conversations.dart';
import 'package:iterra/data/mock/mock_notifications.dart';
import 'package:iterra/data/mock/mock_reviews.dart';
import 'package:iterra/data/models/conversation.dart';
import 'package:iterra/data/models/listing.dart';
import 'package:iterra/data/models/notification_item.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/models/search_filters.dart';
import 'package:iterra/data/repositories/activity_repository.dart';
import 'package:iterra/data/repositories/conversation_repository.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/data/repositories/user_repository.dart';
import 'package:iterra/features/handover/presentation/controllers/handover_controller.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:iterra/features/profile/presentation/controllers/transactions_controller.dart';
import 'package:iterra/features/search/presentation/controllers/listing_search_controller.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';

/// Regression tests for the fixes of the stabilisation pass: each one checks
/// that an action produces the same result wherever its data is shown.
void main() {
  late ListingRepository listings;
  late ActivityRepository activity;
  late ConversationsController deals;
  late TransactionsController transactions;
  late HandoverController handover;

  setUp(() {
    listings = ListingRepository();
    activity = ActivityRepository();
    deals = ConversationsController(ConversationRepository(), listings, activity, replyDelay: const Duration(milliseconds: 10));
    transactions = TransactionsController(activity);
    handover = HandoverController(listings, deals, transactions);
  });

  tearDown(() {
    handover.dispose();
    deals.dispose();
  });

  group('Handover', () {
    test('as a buyer: the seller is the other person and the ledger records a purchase', () {
      handover.start('l05', conversationId: 'c2');
      expect(handover.counterpartId, 'u2');
      expect(handover.iAmSeller, isFalse);
      handover.complete();
      final r = transactions.all.first;
      expect(r.sold, isFalse);
      expect(r.counterpartId, 'u2');
      expect(r.recordNo, HandoverController.firstRecordNo);
      expect(listings.byId('l05').isSold, isTrue);
      expect(deals.isClosed('c2'), isTrue);
      expect(deals.stageOf('c2'), 3);
    });

    test('as a seller: the buyer is the other person and the ledger records a sale', () {
      handover.start('l13', conversationId: 'c4');
      expect(handover.counterpartId, 'u8');
      expect(handover.iAmSeller, isTrue);
      handover.complete();
      final r = transactions.all.first;
      expect(r.sold, isTrue);
      expect(r.counterpartId, 'u8');
      // The confirmation is written into the selling conversation.
      expect(deals.messages('c4').whereType<SystemNote>().last.text.en, 'Handover confirmed');
    });

    test('each handover gets its own record number', () {
      handover
        ..start('l05', conversationId: 'c2')
        ..complete()
        ..start('l21', conversationId: 'c3')
        ..complete();
      expect(transactions.all.take(2).map((r) => r.recordNo), [HandoverController.firstRecordNo + 1, HandoverController.firstRecordNo]);
    });

    test('rating a ledger record targets that record and its person', () {
      final record = transactions.all.firstWhere((r) => !r.rated);
      handover.startReview(record);
      expect(handover.recordNo, record.recordNo);
      expect(handover.counterpartId, record.counterpartId);
      expect(handover.listingId, record.listingId);
    });
  });

  group('Reservations and chat', () {
    test('cancelling a reservation is reflected in the conversation', () {
      expect(deals.hasReservation('c2'), isTrue);
      expect(deals.meetingAgreed('c2'), isTrue);
      deals.cancelReservation('l05');
      expect(deals.hasReservation('c2'), isFalse);
      expect(deals.meetingAgreed('c2'), isFalse);
      expect(deals.stageOf('c2'), 0);
      expect(listings.byId('l05').isActive, isTrue);
      expect(deals.reservations.any((r) => r.listingId == 'l05'), isFalse);
    });

    test('the reservation screen shows the agreed meeting place', () {
      fakeAsync((async) {
        deals.suggestMeeting('c3', 2);
        async.elapse(const Duration(seconds: 1));
        expect(deals.agreedPlaceIndex('c3'), 2);
      });
    });

    test('a counteroffer keeps its note', () {
      final offer = deals.messages('c4').whereType<OfferMessage>().first;
      deals.sendCounter('c4', offer, 1800, note: 'Can meet today');
      final last = deals.messages('c4').last;
      expect(last, isA<TextMessage>());
      expect((last as TextMessage).text.en, 'Can meet today');
    });

    test('new offers never reuse a number from the history', () {
      final used = {for (final ms in buildMockMessages().values) ...ms.whereType<OfferMessage>().map((m) => m.number)};
      expect(used.contains(deals.nextOfferNo), isFalse);
      expect(deals.nextOfferNo, greaterThan(used.reduce((a, b) => a > b ? a : b)));
    });
  });

  group('Saved searches', () {
    test('re-running a saved search applies its filters, not just its title', () {
      final c = ListingSearchController(listings, activity);
      c.browseCategory('clothing');
      c.saveCurrentSearch(label: 'Clothing', summary: 'Clothing');
      c.searchFor('something else');
      c.runSaved(c.savedSearches.first);
      expect(c.filters.categoryId, 'clothing');
      expect(c.results, isNotEmpty);
      expect(c.results.every((l) => l.categoryId == 'clothing'), isTrue);
      c.dispose();
    });

    test('the same search cannot be saved twice', () {
      final c = ListingSearchController(listings, activity);
      c.searchFor('coat');
      expect(c.saveCurrentSearch(label: 'coat', summary: 'All'), isTrue);
      expect(c.saveCurrentSearch(label: 'coat', summary: 'All'), isFalse);
      c.dispose();
    });
  });

  group('Sell', () {
    test('a saved draft keeps everything typed when resumed', () {
      final sell = SellController(listings, activity);
      sell
        ..startDraft('phones')
        ..setTitle('Pixel 7')
        ..setDescription('Like new, with case')
        ..setPrice('42000')
        ..setField('model', 'Pixel 7')
        ..setField('storage', '256 GB')
        ..setCondition(ItemCondition.likeNew)
        ..saveDraft();
      expect(sell.draft, isNull);
      sell.resumeDraft(sell.savedDrafts.first);
      final d = sell.draft!;
      expect(d.title, 'Pixel 7');
      expect(d.description, 'Like new, with case');
      expect(d.price, '42000');
      expect(d.fieldValues['model'], 'Pixel 7');
      expect(d.fieldValues['storage'], '256 GB');
      expect(d.condition, ItemCondition.likeNew);
      sell.dispose();
    });

    test('a published listing keeps its category details', () {
      fakeAsync((async) {
        final sell = SellController(listings, activity);
        sell
          ..startDraft('clothing')
          ..setTitle('Linen shirt')
          ..setPrice('2500')
          ..setField('brand', 'Zara')
          ..setField('size', 'L')
          ..publish(online: true);
        async.elapse(const Duration(seconds: 30));
        final l = listings.byId(sell.publishedListingId!);
        final attrs = {for (final a in l.attributes) a.label.en: a.value.en};
        expect(attrs['Size'], 'L');
        expect(attrs['Brand'], 'Zara');
        sell.dispose();
      });
    });
  });

  group('Mock data is coherent', () {
    final repo = ListingRepository();
    final conversations = buildMockConversations();
    final messages = buildMockMessages();

    test('every ledger record matches its listing and the other person', () {
      for (final r in mockTransactions) {
        final l = repo.byId(r.listingId);
        expect(l.id, r.listingId, reason: 'record ${r.recordNo} points to a missing listing');
        expect(l.status, ListingStatus.sold, reason: 'record ${r.recordNo}: a handed-over item must be sold');
        expect(l.sellerId, r.sold ? UserRepository.meId : r.counterpartId, reason: 'record ${r.recordNo}');
      }
    });

    test('reviews about me come from people I exchanged with, on that record', () {
      for (final rv in mockReviews.where((r) => r.subjectId == UserRepository.meId)) {
        final record = mockTransactions.where((t) => t.recordNo == rv.handoverNo);
        expect(record, isNotEmpty, reason: 'review ${rv.handoverNo} has no record');
        expect(record.first.counterpartId, rv.authorId);
      }
      expect(mockReviews.every((r) => r.authorId != r.subjectId), isTrue);
    });

    test('every reservation I hold appears in its conversation', () {
      for (final r in mockReservations) {
        expect(repo.byId(r.listingId).isReserved, isTrue);
        expect(messages[r.conversationId]!.whereType<ReservationMessage>(), isNotEmpty, reason: r.conversationId);
        expect(conversations.firstWhere((c) => c.id == r.conversationId).listingId, r.listingId);
      }
      expect(repo.byId(mockExpiredReservation.listingId).sellerId, isNot(UserRepository.meId));
    });

    test('notifications point to existing listings and conversations', () {
      for (final n in mockNotifications) {
        expect(repo.maybeById(n.listingId), isNotNull, reason: n.id);
        if (n.target == NotificationTarget.conversation) {
          expect(conversations.any((c) => c.id == n.conversationId), isTrue, reason: n.id);
        }
      }
    });

    test('saved searches carry real filters', () {
      expect(mockSavedSearches.every((s) => !s.filters.sameSearchAs(const SearchFilters())), isTrue);
    });
  });
}
