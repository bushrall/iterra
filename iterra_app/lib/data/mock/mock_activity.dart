import '../../core/utils/app_clock.dart';
import '../../core/l10n/localized_text.dart';
import '../models/listing_draft.dart';
import '../models/reference_data.dart';
import '../models/reservation.dart';
import '../models/saved_search.dart';
import '../models/search_filters.dart';
import '../models/transaction_record.dart';

/// Saved searches with alerts.
const mockSavedSearches = <SavedSearch>[
  SavedSearch(
    id: 'ss1',
    query: 'Wool coat',
    summary: 'Alger · < 12 000',
    filters: SearchFilters(query: 'wool coat', maxPrice: 12000, wilayas: {'alger'}),
    newMatches: 3,
  ),
  SavedSearch(
    id: 'ss2',
    query: 'iPhone 11',
    summary: 'Phones',
    filters: SearchFilters(query: 'iphone 11', categoryId: 'phones'),
    newMatches: 1,
  ),
  SavedSearch(
    id: 'ss3',
    query: 'Oak desk',
    summary: 'Home · Blida',
    filters: SearchFilters(query: 'oak desk', categoryId: 'home', wilayas: {'blida'}),
  ),
];

/// Recent search queries.
const mockRecentQueries = ['wool coat', 'iphone 11 pro', 'brass'];

/// Favourites at first launch.
const mockFavouriteIds = {'l02', 'l07', 'l15', 'l21'};

/// Items I reserved as a buyer. Deadlines are relative to today so the
/// countdowns always make sense; they match the reservation documents in
/// `mock_conversations.dart` ([mockHoldC2], [mockHoldC3]).
List<Reservation> get mockReservations => [
      Reservation(listingId: 'l05', conversationId: 'c2', heldUntil: mockHoldC2, code: 'R-0418', meetingAgreed: true),
      Reservation(listingId: 'l21', conversationId: 'c3', heldUntil: mockHoldC3, code: 'R-0422'),
    ];

/// Hold on l05 (conversation c2): tomorrow 18:00, the day of the agreed meeting.
DateTime get mockHoldC2 => AppClock.dayAt(1, 18);

/// Meeting agreed in c2: tomorrow 17:00 ("See you at 17:00").
DateTime get mockMeetingC2 => AppClock.dayAt(1, 17);

/// Hold on l21 (conversation c3): nine hours from now.
DateTime get mockHoldC3 => AppClock.hoursFromNow(9);

/// An expired reservation (shown from the "Reservation expired" notification):
/// it ended yesterday at 18:00.
Reservation get mockExpiredReservation =>
    Reservation(listingId: 'l20', conversationId: 'nl20', heldUntil: AppClock.dayAt(-1, 18), code: 'R-0399', status: ReservationStatus.expired);

/// Drafts waiting on the dashboard.
const mockDrafts = <SavedDraft>[
  SavedDraft(
    id: 'd1',
    title: LocalizedText('Oak desk, 120 cm', 'Bureau en chêne, 120 cm', 'مكتب بلوط 120 سم'),
    categoryId: 'home',
    photoCount: 2,
    uploadFailed: true,
    price: '5000',
    description: 'Solid oak top, two drawers. A few marks on the left side.',
    condition: ItemCondition.good,
    fieldValues: {'dims': '120 × 60 × 75', 'material': 'Oak'},
  ),
  SavedDraft(
    id: 'd2',
    title: LocalizedText('Running shoes EU 40', 'Baskets pointure 40', 'حذاء جري 40'),
    categoryId: 'shoes',
    photoCount: 3,
    uploadFailed: false,
    price: '2800',
    fieldValues: {'what': 'Running shoes', 'brand': 'Kalenji'},
  ),
];

/// The transaction ledger (confirmed handovers).
const mockTransactions = <TransactionRecord>[
  TransactionRecord(recordNo: 193, listingId: 'l26', sold: true, date: '28.11.26', amount: 5600, counterpartId: 'u4', rated: true),
  TransactionRecord(recordNo: 182, listingId: 'l29', sold: false, date: '24.11.26', amount: 2800, counterpartId: 'u2', rated: false),
  TransactionRecord(recordNo: 171, listingId: 'l18', sold: true, date: '17.11.26', amount: 32000, counterpartId: 'u7', rated: true),
  TransactionRecord(recordNo: 160, listingId: 'l30', sold: false, date: '09.11.26', amount: 3100, counterpartId: 'u7', rated: true),
  TransactionRecord(recordNo: 149, listingId: 'l31', sold: false, date: '30.10.26', amount: 1800, counterpartId: 'u9', rated: true),
];
