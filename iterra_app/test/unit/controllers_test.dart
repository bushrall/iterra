import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/data/models/conversation.dart';
import 'package:iterra/data/models/notification_item.dart';
import 'package:iterra/data/models/search_filters.dart';
import 'package:iterra/data/repositories/activity_repository.dart';
import 'package:iterra/data/repositories/conversation_repository.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/features/handover/presentation/controllers/handover_controller.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:iterra/features/notifications/presentation/controllers/notifications_controller.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:iterra/features/profile/presentation/controllers/transactions_controller.dart';
import 'package:iterra/features/saved/presentation/controllers/favorites_controller.dart';
import 'package:iterra/features/search/presentation/controllers/listing_search_controller.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';

void main() {
  group('SessionController', () {
    test('logs in with the demo account', () {
      final s = SessionController();
      expect(s.login(SessionController.demoEmail, SessionController.demoPassword), LoginResult.success);
      expect(s.signedIn, isTrue);
    });

    test('counts wrong passwords and locks out', () {
      final s = SessionController();
      expect(s.login(SessionController.demoEmail, 'nope'), LoginResult.wrongPassword);
      expect(s.attemptsLeft, SessionController.maxLoginAttempts - 1);
      s.login(SessionController.demoEmail, 'nope');
      expect(s.login(SessionController.demoEmail, 'nope'), LoginResult.lockedOut);
      expect(s.login(SessionController.demoEmail, SessionController.demoPassword), LoginResult.lockedOut);
    });

    test('rejects an unknown email', () {
      expect(SessionController().login('who@else.dz', 'x'), LoginResult.unknownEmail);
    });

    test('verification code', () {
      final s = SessionController();
      expect(s.verifyCode('000000'), isFalse);
      expect(s.verifyCode(SessionController.demoVerificationCode), isTrue);
    });
  });

  group('Search', () {
    test('query narrows the results and an absurd query finds nothing', () {
      final listings = ListingRepository();
      final all = listings.search(const SearchFilters());
      expect(all, isNotEmpty);
      expect(listings.search(const SearchFilters(query: 'gramophone')), isEmpty);
    });

    test('price filter and sort order are applied', () {
      final listings = ListingRepository();
      final cheap = listings.search(const SearchFilters(maxPrice: 5000, sort: SortOrder.priceLow));
      expect(cheap.every((l) => l.price <= 5000), isTrue);
      for (var i = 1; i < cheap.length; i++) {
        expect(cheap[i - 1].price <= cheap[i].price, isTrue);
      }
    });

    test('saved searches can be added, toggled and removed', () {
      final c = ListingSearchController(ListingRepository(), ActivityRepository());
      final before = c.savedSearches.length;
      c.searchFor('coat');
      c.saveCurrentSearch(label: 'coat', summary: 'All');
      expect(c.savedSearches.length, before + 1);
      final id = c.savedSearches.first.id;
      final alerts = c.savedSearches.first.alertsOn;
      c.toggleAlerts(id);
      expect(c.savedSearches.firstWhere((x) => x.id == id).alertsOn, !alerts);
      c.deleteSavedSearch(id);
      expect(c.savedSearches.length, before);
      c.dispose();
    });
  });

  test('FavoritesController toggles', () {
    final f = FavoritesController(ActivityRepository());
    final wasFav = f.isFavourite('l07');
    f.toggle('l07');
    expect(f.isFavourite('l07'), !wasFav);
    f.toggle('l07');
    expect(f.isFavourite('l07'), wasFav);
  });

  test('NotificationsController filters and marks read', () {
    final n = NotificationsController(ActivityRepository());
    expect(n.unreadCount, greaterThan(0));
    n.setFilter(NotificationKind.offer);
    expect(n.inGroup(NotificationGroup.today).every((x) => x.kind == NotificationKind.offer), isTrue);
    n.markAllRead();
    expect(n.unreadCount, 0);
  });

  test('ConversationsController: an offer is sent then accepted by the seller', () {
    fakeAsync((async) {
      final listings = ListingRepository();
      final deals = ConversationsController(ConversationRepository(), listings, ActivityRepository(), replyDelay: const Duration(milliseconds: 10));
      final listing = listings.byId('l07');
      final id = deals.sendOffer(listing, 5000);
      expect(deals.messages(id).last, isA<OfferMessage>());
      async.elapse(const Duration(seconds: 2));
      expect(deals.messages(id).whereType<OfferMessage>().last.status, OfferStatus.accepted);
      deals.dispose();
    });
  });

  test('ConversationsController blocks and unblocks', () {
    final deals = ConversationsController(ConversationRepository(), ListingRepository(), ActivityRepository());
    final before = deals.blockedUserIds.length;
    deals.block('u3');
    expect(deals.isBlocked('u3'), isTrue);
    deals.unblock('u3');
    expect(deals.blockedUserIds.length, before);
    deals.dispose();
  });

  group('HandoverController', () {
    HandoverController make() {
      final listings = ListingRepository();
      final activity = ActivityRepository();
      final deals = ConversationsController(ConversationRepository(), listings, activity);
      return HandoverController(listings, deals, TransactionsController(activity))..start('l05');
    }

    test('accepts the right code', () {
      final h = make();
      var ok = false;
      for (final d in HandoverController.demoCode.split('')) {
        ok = h.press(d);
      }
      expect(ok, isTrue);
      expect(h.entryState, CodeEntryState.accepted);
    });

    test('three wrong codes lock the keypad', () {
      final h = make();
      for (var attempt = 0; attempt < HandoverController.maxAttempts; attempt++) {
        for (final d in '111111'.split('')) {
          h.press(d);
        }
      }
      expect(h.entryState, CodeEntryState.locked);
      expect(h.press('4'), isFalse);
    });
  });

  test('SellController publishes a draft into the listing repository', () {
    fakeAsync((async) {
      final listings = ListingRepository();
      final sell = SellController(listings, ActivityRepository());
      final before = listings.all.length;
      sell
        ..startDraft('clothing')
        ..addPhoto()
        ..setTitle('Linen shirt')
        ..setPrice('2500')
        ..publish(online: true);
      async.elapse(const Duration(seconds: 30));
      expect(sell.phase, UploadPhase.done);
      expect(listings.all.length, before + 1);
      expect(listings.byId(sell.publishedListingId!).price, 2500);
      sell.dispose();
    });
  });

  test('SellController waits for the network when offline', () {
    fakeAsync((async) {
      final sell = SellController(ListingRepository(), ActivityRepository());
      sell
        ..startDraft('clothing')
        ..publish(online: false);
      async.elapse(const Duration(seconds: 5));
      expect(sell.phase, UploadPhase.waitingForNetwork);
      sell.resume();
      async.elapse(const Duration(seconds: 30));
      expect(sell.phase, UploadPhase.done);
      sell.dispose();
    });
  });
}
