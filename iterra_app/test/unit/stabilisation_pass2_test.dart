import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/core/utils/app_clock.dart';
import 'package:iterra/data/mock/mock_activity.dart';
import 'package:iterra/data/models/conversation.dart';
import 'package:iterra/data/repositories/activity_repository.dart';
import 'package:iterra/data/repositories/conversation_repository.dart';
import 'package:iterra/data/repositories/listing_repository.dart';
import 'package:iterra/data/repositories/user_repository.dart';
import 'package:iterra/features/messages/domain/meeting_slots.dart';
import 'package:iterra/features/messages/presentation/controllers/conversations_controller.dart';
import 'package:iterra/features/sell/presentation/controllers/sell_controller.dart';

/// Wednesday 3 December 2025, 16:00.
final wed = DateTime(2025, 12, 3, 16);

/// Regression tests for the second stabilisation pass: meeting times,
/// reservation deadlines, the offers setting and profile statistics.
void main() {
  late ListingRepository listings;
  late ActivityRepository activity;
  late ConversationsController deals;

  setUp(() {
    AppClock.pin(wed);
    listings = ListingRepository();
    activity = ActivityRepository();
    deals = ConversationsController(ConversationRepository(), listings, activity, replyDelay: const Duration(milliseconds: 10));
  });

  tearDown(() {
    deals.dispose();
    AppClock.reset();
  });

  group('Meeting time', () {
    test('the three slots resolve to real dates', () {
      expect(wed.weekday, DateTime.wednesday);
      expect(MeetingSlots.resolve(0), DateTime(2025, 12, 3, 18));
      expect(MeetingSlots.resolve(1), DateTime(2025, 12, 4, 17));
      expect(MeetingSlots.resolve(2), DateTime(2025, 12, 6, 11));
    });

    test('a weekday slot whose time has passed moves to next week', () {
      AppClock.pin(DateTime(2025, 12, 4, 18)); // Thursday 18:00
      expect(MeetingSlots.resolve(1), DateTime(2025, 12, 11, 17));
    });

    test('the chosen time is stored and becomes the agreed time', () {
      fakeAsync((async) {
        final at = MeetingSlots.resolve(2);
        deals.suggestMeeting('c3', 1, at: at);
        final m = deals.messages('c3').whereType<MeetingMessage>().last;
        expect(m.at, at);
        async.elapse(const Duration(seconds: 5)); // the seller agrees
        expect(deals.agreedMeeting('c3')?.at, at);
        expect(deals.agreedMeeting('c3')?.placeIndex, 1);
      });
    });

    test('written as a day, date and time in every language', () {
      final d = DateTime(2025, 12, 4, 17);
      expect(const AppStrings(AppLanguage.en).dayDateTime(d), 'Thu 04.12 · 17:00');
      expect(const AppStrings(AppLanguage.fr).dayDateTime(d), 'jeu. 04.12 · 17 h');
      expect(const AppStrings(AppLanguage.ar).dayDateTime(d), 'الخميس 04.12 · 17:00');
      expect(const AppStrings(AppLanguage.fr).hourOf(DateTime(2025, 12, 4, 17, 30)), '17 h 30');
    });
  });

  group('Reservation deadlines', () {
    test('the mock holds are relative to today and agree with the chat', () {
      final l05 = deals.reservationFor('l05')!;
      expect(l05.heldUntil, DateTime(2025, 12, 4, 18));
      expect(l05.hoursLeft, 26);
      final doc = deals.messages('c2').whereType<ReservationMessage>().single;
      expect(doc.until, l05.heldUntil);
      expect(deals.agreedMeeting('c2')!.at.isBefore(l05.heldUntil), isTrue);
      expect(deals.reservationFor('l21')!.hoursLeft, 9);
      expect(mockExpiredReservation.hoursLeft, 0);
      expect(mockExpiredReservation.heldUntil, DateTime(2025, 12, 2, 18));
    });

    test('the countdown follows the clock', () {
      AppClock.pin(wed.add(const Duration(hours: 10, minutes: 30)));
      expect(deals.reservationFor('l05')!.hoursLeft, 16);
      AppClock.pin(DateTime(2025, 12, 5));
      expect(deals.reservationFor('l05')!.hoursLeft, 0);
    });

    test('a new reservation holds for 24 h from now', () {
      fakeAsync((async) {
        deals.requestReservation('c1');
        async.elapse(const Duration(seconds: 5));
        final r = deals.reservationFor('l01')!;
        expect(r.heldUntil, wed.add(const Duration(hours: 24)));
        expect(r.hoursLeft, 24);
      });
    });

    test('a hold on one of my listings is known from the selling thread', () {
      final offer = deals.messages('c4').whereType<OfferMessage>().firstWhere((o) => o.status == OfferStatus.pending);
      expect(deals.holdEndFor('l13'), isNull);
      deals.acceptOffer('c4', offer);
      expect(deals.holdEndFor('l13'), wed.add(const Duration(hours: 24)));
    });

    test('relative day labels', () {
      const en = AppStrings(AppLanguage.en);
      expect(en.relativeDayTime(DateTime(2025, 12, 4, 18), wed), 'tomorrow 18:00');
      expect(en.relativeDayTime(DateTime(2025, 12, 3, 18), wed), 'today 18:00');
      expect(en.relativeDayTime(DateTime(2025, 12, 6, 11), wed), 'Sat 11:00');
      expect(const AppStrings(AppLanguage.fr).relativeDayTime(DateTime(2025, 12, 4, 18), wed), 'demain 18 h');
    });
  });

  group('Open to offers', () {
    for (final open in [true, false]) {
      test('publishing keeps "open to offers" = $open', () {
        fakeAsync((async) {
          final sell = SellController(listings, activity);
          sell
            ..startDraft('clothing')
            ..setTitle('Linen shirt')
            ..setPrice('2500');
          if (!open) sell.toggleOffers();
          sell.publish(online: true);
          async.elapse(const Duration(seconds: 30));
          expect(listings.byId(sell.publishedListingId!).openToOffers, open);
          sell.dispose();
        });
      });
    }

    test('status changes keep the setting', () {
      fakeAsync((async) {
        final sell = SellController(listings, activity);
        sell
          ..startDraft('clothing')
          ..setTitle('Linen shirt')
          ..setPrice('2500')
          ..toggleOffers()
          ..publish(online: true);
        async.elapse(const Duration(seconds: 30));
        final l = listings.byId(sell.publishedListingId!);
        expect(l.copyWith(status: l.status).openToOffers, isFalse);
        sell.dispose();
      });
    });
  });

  group('Profile statistics', () {
    final users = UserRepository();

    test('no reviews → no rating split at all', () {
      expect(users.byId('u10').reviewCount, 0);
      expect(users.ratingDistribution('u10'), isEmpty);
    });

    test('a 5.0 average means every review has five stars', () {
      expect(users.byId('u4').rating, 5.0);
      expect(users.ratingDistribution('u4')![5], 100);
    });

    test('the split is unknown when only some reviews are on the device', () {
      expect(users.reviewsAbout('u1').length, lessThan(users.byId('u1').reviewCount));
      expect(users.ratingDistribution('u1'), isNull);
    });

    test('the reply rate comes with the profile, not from the screen', () {
      expect(users.me.replyRate, 96);
      expect(users.byId('u1').replyRate, isNull);
    });
  });
}
