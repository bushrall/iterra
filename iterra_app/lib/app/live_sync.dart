import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/l10n/app_language.dart';
import '../data/local/local_preferences.dart';
import '../data/remote/account_dto.dart';
import '../data/remote/api_exception.dart';
import '../data/repositories/activity_repository.dart';
import '../data/repositories/listing_repository.dart';
import '../data/repositories/user_repository.dart';
import '../features/account/live_activity_controllers.dart';
import '../features/discovery/picks_controller.dart';
import '../features/discovery/taste_log.dart';
import '../features/home/presentation/controllers/home_controller.dart';
import '../features/messages/presentation/controllers/live_conversations_controller.dart';
import '../features/onboarding/presentation/controllers/live_session_controller.dart';
import '../features/search/presentation/controllers/listing_search_controller.dart';
import '../features/sell/presentation/controllers/sell_controller.dart';
import '../features/settings/presentation/controllers/app_settings_controller.dart';
import 'live_backend.dart';
import '../features/handover/presentation/controllers/live_handover_controller.dart';

/// Keeps the phone and the backend in step: loads the account when somebody
/// signs in, forgets it when they leave, asks for news while the app is
/// open, and carries preferences in both directions. The controllers do the
/// loading; this class only decides when.
class LiveSync with WidgetsBindingObserver {
  LiveSync({
    required this.backend,
    required this.session,
    required this.settings,
    required this.listings,
    required this.people,
    required this.activity,
    required this.deals,
    required this.favorites,
    required this.transactions,
    required this.notifications,
    required this.reports,
    required this.search,
    required this.home,
    required this.handover,
    required this.sell,
    required this.picks,
    required this.taste,
    this.store = const LocalPreferences(),
  });

  final LiveBackend backend;
  final LiveSessionController session;
  final AppSettingsController settings;
  final ListingRepository listings;
  final UserRepository people;
  final ActivityRepository activity;
  final LiveConversationsController deals;
  final LiveFavoritesController favorites;
  final LiveTransactionsController transactions;
  final LiveNotificationsController notifications;
  final LiveReportsController reports;
  final ListingSearchController search;
  final HomeController home;
  final LiveHandoverController handover;
  final SellController sell;
  final PicksController picks;
  final TasteLog taste;
  final LocalPreferences store;

  static const _recentKey = 'viewed';

  int? _account;
  MeDto? _applied;
  Timer? _timer;
  Timer? _settingsPatch;
  int _pushes = 0;
  int _lastRecord = 0;
  String? _registeredToken;
  String? _savedSearches;
  bool _ready = false;
  bool _visible = true;
  bool _disposed = false;

  /// Loads what the phone kept, then follows the session. Completes when the
  /// first screen can be chosen; nothing here waits for the network.
  Future<void> start() async {
    final (saved, searches) = await (store.read(LocalPreferences.settings), store.read(LocalPreferences.searches)).wait;
    if (_disposed) return;
    if (saved.isNotEmpty) settings.restore(saved);
    await session.restore();
    if (_disposed) return;
    if (session.signedIn) {
      _restoreSearches(searches);
      session.restorePreferences(await store.read(LocalPreferences.onboarding));
    }
    _ready = true;
    unawaited(backend.phone.check());
    WidgetsBinding.instance.addObserver(this);
    backend.client.onReachability = settings.setOnline;
    backend.push
      ..addListener(_onPush)
      ..shouldShow = _shouldShow;
    session.addListener(_onSession);
    settings.addListener(_onSettings);
    search.addListener(_saveSearches);
    home.addListener(_saveSearches);
    search.onSearched = taste.searched;
    handover.addListener(_onHandover);
    deals.onVisibilityChanged = _onVisibility;
    _onSession();
    unawaited(session.loadOptions());
  }

  void _restoreSearches(Map<String, dynamic> json) {
    try {
      search.restore(json);
      for (final id in (json[_recentKey] as List? ?? const []).reversed) {
        home.recordView(id as String);
      }
    } catch (e) {
      debugPrint('Iterra: saved searches not readable ($e)');
    }
  }

  void _saveSearches() {
    if (!session.signedIn) return;
    // The search also tells when the catalogue changes: skip those.
    final json = {...search.toJson(), _recentKey: home.recentlyViewed};
    final text = jsonEncode(json);
    if (text == _savedSearches) return;
    _savedSearches = text;
    unawaited(store.write(LocalPreferences.searches, json));
  }

  String? _savedPreferences;

  /// What was chosen for "Picked for you" stays on the phone.
  void _savePreferences() {
    if (!session.signedIn) return;
    final json = session.preferencesJson();
    final text = jsonEncode(json);
    if (text == _savedPreferences) return;
    _savedPreferences = text;
    unawaited(store.write(LocalPreferences.onboarding, json));
  }

  // ── session ──
  void _onSession() {
    _savePreferences();
    final me = session.me;
    if (me != null && !identical(me, _applied)) {
      _applied = me;
      people.put(me.profile);
      settings.applyAccount(
        contactPolicy: ContactPolicy.values.asNameMap()[me.contactPolicy] ?? ContactPolicy.anyone,
        muted: _muted(me),
        quietHours: me.quietHours,
      );
    }
    final account = backend.ids.myNumber;
    if (account == _account) return;
    final previous = _account;
    _account = account;
    unawaited(sell.useAccount(account));
    taste.active = account != null;
    listings.changeOwner(previous == null ? null : 'u$previous');
    if (previous != null) _forget();
    _timer?.cancel();
    if (account == null) return;
    if (me != null) people.put(me.profile);
    session.restoreInterests();
    unawaited(_loadAccount());
    _registerDevice();
    _timer = Timer.periodic(backend.syncInterval, (_) => _news());
  }

  void _forget() {
    deals.clear();
    reports.clear();
    people.clear();
    activity.clearAccount();
    search.clearAll();
    home.clearRecent();
    picks.clear();
    _registeredToken = null;
    _savedSearches = null;
    _applied = null;
    unawaited(store.remove(LocalPreferences.searches));
  }

  Future<void> _loadAccount() => Future.wait([
        session.refresh(),
        deals.load(),
        favorites.load(),
        transactions.load(),
        notifications.refresh(),
        reports.load(),
        sell.syncDrafts(),
        picks.load(),
        listings.loadSeller(AccountIds.me).onError<ApiException>((e, _) => debugPrint('Iterra: my listings not loaded ($e)')),
      ]);

  /// Everything of mine again ("pull to refresh" on my pages).
  Future<void> refresh() async {
    // What was just looked at counts for the next selection.
    await taste.flush();
    if (session.signedIn) await _loadAccount();
  }

  void _news() {
    if (!_visible || !session.signedIn) return;
    unawaited(deals.refreshInbox());
    unawaited(_refreshNotifications());
  }

  /// A sale was just recorded: the ledger, where the review starts, and my
  /// numbers follow at once.
  void _onHandover() {
    final record = handover.recordNo;
    if (!handover.completed || record == 0 || record == _lastRecord) return;
    _lastRecord = record;
    if (transactions.all.any((t) => t.recordNo == record)) return;
    unawaited(transactions.load());
    unawaited(session.refresh());
  }

  /// A new notification about a deal means that more than the chat changed.
  Future<void> _refreshNotifications() async {
    final before = activity.notifications.firstOrNull?.id;
    await notifications.refresh();
    if (_disposed || activity.notifications.firstOrNull?.id == before) return;
    unawaited(deals.load());
    unawaited(transactions.load());
    unawaited(session.refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (visible == _visible) return;
    _visible = visible;
    deals.active = visible;
    if (!visible) {
      unawaited(taste.flush());
      return sell.autosaveNow();
    }
    unawaited(sell.syncDrafts());
    // It may have been changed in the phone's settings meanwhile.
    unawaited(backend.phone.check());
    unawaited(session.loadOptions());
    _news();
    if (listings.isOlderThan(const Duration(minutes: 10))) unawaited(_reloadFeed());
  }

  /// A block was made or lifted: the server knows what I may see now.
  void _onVisibility() {
    if (!session.signedIn) return;
    unawaited(_reloadFeed());
    unawaited(favorites.load());
    unawaited(transactions.load());
    unawaited(picks.load(fresh: true));
  }

  Future<void> _reloadFeed() async {
    try {
      await listings.fetchListings();
    } on ApiException catch (e) {
      debugPrint('Iterra: the feed stays as it was ($e)');
    }
  }

  // ── push ──
  void _onPush() {
    _registerDevice();
    if (backend.push.received == _pushes) return;
    _pushes = backend.push.received;
    deals.refreshOpen();
    _news();
  }

  bool _shouldShow(Map<String, String> data) {
    final id = int.tryParse(data['conversation_id'] ?? '');
    return !(_visible && data['kind'] == 'message' && id != null && deals.isOpen(LiveConversationsController.idOf(id)));
  }

  void _registerDevice() {
    final token = backend.push.token;
    if (token == null || !session.signedIn || token == _registeredToken) return;
    _registeredToken = token;
    final platform = defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
    unawaited(backend.api.registerDevice(token, platform: platform).catchError((Object e) {
      _registeredToken = null; // tried again with the next event
      debugPrint('Iterra: phone not registered for notifications ($e)');
    }));
  }

  // ── preferences ──
  Set<NotificationChannel> _muted(MeDto me) =>
      {for (final c in me.mutedChannels) ?NotificationChannel.values.asNameMap()[c]};

  void _onSettings() {
    if (!_ready) return;
    unawaited(store.write(LocalPreferences.settings, settings.toJson()));
    _settingsPatch?.cancel();
    _settingsPatch = Timer(const Duration(milliseconds: 700), _sendSettings);
  }

  /// Sends what differs from the account. Switches flipped quickly go
  /// together. A failure puts them back to what the account says.
  Future<void> _sendSettings() async {
    final me = session.me;
    if (me == null) return;
    final muted = {
      for (final c in AppSettingsController.accountChannels)
        if (!settings.channelOn(c)) c.name,
    };
    final sameMuted = muted.length == me.mutedChannels.length && muted.containsAll(me.mutedChannels);
    final changes = <String, Object?>{
      if (settings.language.name != me.language && AppLanguage.values.contains(settings.language)) 'language': settings.language.name,
      if (settings.contactPolicy.name != me.contactPolicy) 'contact_policy': settings.contactPolicy.name,
      if (settings.quietHours != me.quietHours) 'quiet_hours': settings.quietHours,
      if (!sameMuted) 'muted_channels': [...muted],
    };
    if (changes.isEmpty) return;
    if (await session.update(changes) || _disposed) return;
    final error = session.lastError;
    if (error == null) return _onSettings(); // another change was running
    if (session.signedIn && !changes.keys.every((k) => k == 'language')) {
      backend.failures.add(error);
      settings.applyAccount(
        contactPolicy: ContactPolicy.values.asNameMap()[me.contactPolicy] ?? ContactPolicy.anyone,
        muted: _muted(me),
        quietHours: me.quietHours,
      );
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _settingsPatch?.cancel();
    if (!_ready) return;
    WidgetsBinding.instance.removeObserver(this);
    backend.client.onReachability = null;
    backend.push
      ..removeListener(_onPush)
      ..shouldShow = null;
    session.removeListener(_onSession);
    settings.removeListener(_onSettings);
    search.removeListener(_saveSearches);
    home.removeListener(_saveSearches);
    handover.removeListener(_onHandover);
    deals.onVisibilityChanged = null;
    search.onSearched = null;
  }
}
