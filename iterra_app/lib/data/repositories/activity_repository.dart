import '../mock/mock_activity.dart';
import '../mock/mock_notifications.dart';
import '../models/listing_draft.dart';
import '../models/notification_item.dart';
import '../models/reservation.dart';
import '../models/saved_search.dart';
import '../models/transaction_record.dart';

/// The signed-in user's activity: notifications, saved searches, favourites,
/// reservations, drafts and transactions. Seeded from mock data unless
/// created with [ActivityRepository.empty].
class ActivityRepository {
  ActivityRepository()
      : notifications = [...mockNotifications],
        savedSearches = [...mockSavedSearches],
        recentQueries = [...mockRecentQueries],
        favouriteIds = {...mockFavouriteIds},
        reservations = [...mockReservations],
        drafts = [...mockDrafts],
        transactions = [...mockTransactions];

  /// Starts empty: the live app fills it from the backend and the phone.
  ActivityRepository.empty()
      : notifications = [],
        savedSearches = [],
        recentQueries = [],
        favouriteIds = {},
        reservations = [],
        drafts = [],
        transactions = [];

  /// Forgets what belongs to the account that signed out. The drafts are
  /// handled by the sell flow, which owns their database.
  void clearAccount() {
    notifications.clear();
    savedSearches.clear();
    recentQueries.clear();
    favouriteIds.clear();
    reservations.clear();
    transactions.clear();
  }

  final List<NotificationItem> notifications;
  final List<SavedSearch> savedSearches;
  final List<String> recentQueries;
  final Set<String> favouriteIds;
  final List<Reservation> reservations;
  final List<SavedDraft> drafts;
  final List<TransactionRecord> transactions;
}
