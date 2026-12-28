import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/local/app_database.dart';
import '../data/local/draft_local_data_source.dart';
import '../data/photos/photo_services.dart';
import 'app_mode.dart';
import 'live_backend.dart';
import 'live_sync.dart';
import 'theme/app_design.dart';
import '../data/remote/listing_api_service.dart';
import '../data/repositories/activity_repository.dart';
import '../data/repositories/conversation_repository.dart';
import '../data/repositories/draft_sync.dart';
import '../data/repositories/listing_repository.dart';
import '../data/repositories/reference_repository.dart';
import '../data/repositories/user_repository.dart';
import '../features/account/live_activity_controllers.dart';
import '../features/handover/presentation/controllers/handover_controller.dart';
import '../features/handover/presentation/controllers/live_handover_controller.dart';
import '../features/handover/presentation/controllers/review_controller.dart';
import '../features/discovery/picks_controller.dart';
import '../features/discovery/taste_log.dart';
import '../features/home/presentation/controllers/home_controller.dart';
import '../features/listings/logic/listing_cubit.dart';
import '../features/messages/presentation/controllers/conversations_controller.dart';
import '../features/messages/presentation/controllers/live_conversations_controller.dart';
import '../features/notifications/presentation/controllers/notifications_controller.dart';
import '../features/onboarding/presentation/controllers/live_session_controller.dart';
import '../features/onboarding/presentation/controllers/session_controller.dart';
import '../features/product/presentation/controllers/reports_controller.dart';
import '../features/profile/presentation/controllers/transactions_controller.dart';
import '../features/saved/presentation/controllers/favorites_controller.dart';
import '../features/search/presentation/controllers/listing_search_controller.dart';
import '../features/sell/presentation/controllers/sell_controller.dart';
import '../features/settings/presentation/controllers/app_settings_controller.dart';

/// Creates the repositories, the API service and the feature controllers
/// once, wires their dependencies explicitly (constructor injection) and
/// exposes them to the widget tree with `provider` (and `flutter_bloc` for
/// the listing cubit). Disposes everything with the app.
///
/// With a [live] backend (the app) every feature runs on it. Without one
/// (older tests, screenshots) they run on the built-in demo data. The
/// screens are the same: they only know the controllers' common interface.
class AppDependencies extends StatefulWidget {
  const AppDependencies({
    super.key,
    required this.child,
    this.live,
    this.settings,
    this.session,
    this.listingApi,
    this.database,
    this.photos,
    this.simulatePhotos = false,
    this.design = AppDesign.legacy,
  });

  final Widget child;

  /// The Iterra backend. Null: demo data.
  final LiveBackend? live;

  /// Optional pre-configured controllers (tests and screenshots).
  final AppSettingsController? settings;
  final SessionController? session;

  /// Backend access for listings. Null: HTTP to `ApiConfig.baseUrl`.
  /// Tests pass an in-memory fake.
  final ListingApiService? listingApi;

  /// Local SQLite database (drafts). Null: `iterra.db` on the phone.
  /// Tests pass an in-memory one.
  final AppDatabase? database;

  /// Product photos: gallery, copies on the phone, upload to the backend
  /// (which stores them on Cloudinary). Null: the real ones. Tests pass fakes.
  final PhotoServices? photos;

  /// Keep the simulated photos instead (screenshots, older journeys).
  final bool simulatePhotos;

  /// Visual version for a newly created settings controller.
  final AppDesign design;

  @override
  State<AppDependencies> createState() => _AppDependenciesState();
}

class _AppDependenciesState extends State<AppDependencies> {
  late final LiveBackend? live = widget.live;

  // Repositories (data layer).
  final reference = const ReferenceRepository();
  late final UserRepository users = switch (live) {
    final live? => UserRepository.live(live.api, live.ids),
    null => UserRepository(),
  };
  late final ListingApiService listingApi = live?.listings ?? widget.listingApi ?? HttpListingApiService();
  late final ListingRepository listings = switch (live) {
    final live? => ListingRepository.live(api: listingApi, market: live.api, people: users, ids: live.ids),
    null => ListingRepository.remote(api: listingApi),
  };
  late final conversationsRepo = live == null ? ConversationRepository() : ConversationRepository.empty();
  late final activity = live == null ? ActivityRepository() : ActivityRepository.empty();
  late final AppDatabase database = widget.database ?? AppDatabase(seedDemoDrafts: live == null);
  late final drafts = DraftLocalDataSource(database);
  late final PhotoServices? photos =
      widget.simulatePhotos ? null : (widget.photos ?? PhotoServices.device(uploader: live?.uploads));

  // Controllers (presentation state).
  late final settings = widget.settings ?? AppSettingsController(design: widget.design);
  late final SessionController session = switch (live) {
    final live? => LiveSessionController(live.api, live.client, live.ids, accounts: live.accounts, google: live.google),
    null => widget.session ?? SessionController(),
  };
  late final home = live == null ? HomeController() : HomeController(loadTime: Duration.zero, recentlyViewed: const []);
  late final listingCubit = ListingCubit(listings);
  late final FavoritesController favorites = switch (live) {
    final live? => LiveFavoritesController(live.api, activity, listings, live.ids, live.failures),
    null => FavoritesController(activity),
  };
  late final search = ListingSearchController(listings, activity);
  late final sell = SellController(listings, activity,
      publisher: listingCubit.publish,
      draftStore: drafts,
      photos: photos,
      wilayaId: live == null ? null : () => session.wilayaId,
      draftSync: switch (live) { final live? => DraftSync(live.api, drafts), null => null });
  late final ConversationsController deals = switch (live) {
    final live? => LiveConversationsController(conversationsRepo, listings, activity,
        api: live.api,
        ids: live.ids,
        people: users,
        failures: live.failures,
        uploader: photos?.uploader,
        picker: photos?.picker,
        chatInterval: live.chatInterval),
    null => ConversationsController(conversationsRepo, listings, activity, photoPicker: photos?.picker),
  };
  late final TransactionsController transactions = switch (live) {
    final live? => LiveTransactionsController(live.api, activity, listings, users, live.ids),
    null => TransactionsController(activity),
  };
  late final HandoverController handover = switch (live) {
    final live? => LiveHandoverController(live.api, listings, deals as LiveConversationsController, live.failures),
    null => HandoverController(listings, deals, transactions),
  };
  late final ReviewController review = switch (live) {
    final live? => LiveReviewController(users, transactions, live.api, users, transactions, live.failures),
    null => ReviewController(users, transactions),
  };
  late final NotificationsController notifications = switch (live) {
    final live? => LiveNotificationsController(live.api, activity, listings, live.ids),
    null => NotificationsController(activity),
  };
  late final ReportsController reports = switch (live) {
    final live? => LiveReportsController(live.api, live.ids, live.failures),
    null => ReportsController(),
  };
  late final picks = PicksController(listings, live?.api);
  late final TasteLog? taste = switch (live) { final live? => TasteLog(live.api), null => null };
  late final LiveSync? sync = switch (live) {
    final live? => LiveSync(
        backend: live,
        session: session as LiveSessionController,
        settings: settings,
        listings: listings,
        people: users,
        activity: activity,
        deals: deals as LiveConversationsController,
        favorites: favorites as LiveFavoritesController,
        transactions: transactions as LiveTransactionsController,
        notifications: notifications as LiveNotificationsController,
        reports: reports as LiveReportsController,
        search: search,
        home: home,
        handover: handover as LiveHandoverController,
        sell: sell,
        picks: picks,
        taste: taste!,
      ),
    null => null,
  };

  @override
  void initState() {
    super.initState();
    // Cross-feature wiring that must work whatever screen is open:
    // a queued upload resumes when the connection comes back, and my public
    // profile follows the name given at registration.
    settings.addListener(_resumeUploads);
    session.addListener(_syncMyName);
    _syncMyName();
    // Drafts saved on the phone (opens or creates the database).
    sell.loadSavedDrafts();
  }

  void _resumeUploads() {
    if (!settings.isOnline) return;
    sell
      ..resume()
      ..syncDrafts();
  }

  void _syncMyName() => users.renameMe(session.displayName);

  @override
  void dispose() {
    sync?.dispose();
    taste?.dispose();
    settings.removeListener(_resumeUploads);
    session.removeListener(_syncMyName);
    for (final c in <ChangeNotifier>[
      home, favorites, search, sell, handover, deals, transactions, review, notifications, reports, picks, listings, users,
      if (widget.settings == null) settings,
      if (widget.session == null || live != null) session,
    ]) {
      c.dispose();
    }
    listingCubit.close();
    // The live services share one client, closed with the backend.
    if (live == null && widget.listingApi == null) listingApi.close();
    if (live == null && widget.photos == null) photos?.uploader.close();
    live?.close();
    if (widget.database == null) {
      // Let queued draft writes finish before closing the connection.
      sell.flushDraftWrites().whenComplete(database.close);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider.value(value: live == null ? AppMode.demo : AppMode.live),
        Provider<LiveBackend?>.value(value: live),
        Provider<LiveSync?>.value(value: sync),
        Provider<TasteLog?>.value(value: taste),
        ChangeNotifierProvider.value(value: picks),
        if (live case final live?) ChangeNotifierProvider.value(value: live.phone),
        Provider<PhotoServices?>.value(value: photos),
        Provider.value(value: reference),
        ChangeNotifierProvider.value(value: users),
        ChangeNotifierProvider.value(value: listings),
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider.value(value: home),
        ChangeNotifierProvider.value(value: favorites),
        ChangeNotifierProvider.value(value: search),
        ChangeNotifierProvider.value(value: sell),
        ChangeNotifierProvider.value(value: deals),
        ChangeNotifierProvider.value(value: transactions),
        ChangeNotifierProvider.value(value: handover),
        ChangeNotifierProvider.value(value: review),
        ChangeNotifierProvider.value(value: notifications),
        ChangeNotifierProvider.value(value: reports),
        BlocProvider.value(value: listingCubit),
      ],
      child: widget.child,
    );
  }
}
