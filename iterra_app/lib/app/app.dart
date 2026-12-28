import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/icons/app_icons.dart';
import '../core/l10n/app_language.dart';
import '../data/local/app_database.dart';
import '../data/photos/photo_services.dart';
import '../data/remote/listing_api_service.dart';
import '../features/onboarding/presentation/controllers/session_controller.dart';
import '../features/settings/presentation/controllers/app_settings_controller.dart';
import '../shared/widgets/indicators/plate_shimmer.dart';
import '../core/l10n/app_strings.dart';
import '../core/notifications/push_inbox.dart';
import '../data/remote/api_exception.dart';
import '../features/onboarding/presentation/controllers/live_session_controller.dart';
import '../shared/widgets/feedback/app_toast.dart';
import 'app_dependencies.dart';
import 'launch_animation.dart';
import 'live_backend.dart';
import 'live_sync.dart';
import 'routes/app_router.dart';
import 'routes/route_names.dart';
import 'theme/app_design.dart';
import 'theme/dark_theme.dart';
import 'theme/light_theme.dart';

/// Root widget: dependencies, theme (light/dark), language + text direction, router.
class IterraApp extends StatelessWidget {
  const IterraApp({super.key, this.live, this.initialLocation, this.settings, this.session, this.listingApi, this.database, this.photos, this.simulatePhotos = false, this.design = AppDesign.legacy, this.launchAnimation = false});

  /// The Iterra backend, given by `main.dart`. Null (older tests and
  /// screenshots): the built-in demo data.
  final LiveBackend? live;

  /// First screen. Null (a real launch): restore the saved session first,
  /// then open Home if someone is signed in, Welcome otherwise. Tests and
  /// screenshots pass a route to open it directly.
  final String? initialLocation;
  final AppSettingsController? settings;
  final SessionController? session;

  /// Optional backend fake (tests). The app uses HTTP to the configured API.
  final ListingApiService? listingApi;

  /// Optional local database (tests use an in-memory one).
  final AppDatabase? database;

  /// Gallery, photo storage and upload (tests pass fakes). Null: the
  /// device gallery and the backend's upload endpoint.
  final PhotoServices? photos;

  /// True keeps the simulated photos of the prototype (screenshots and
  /// the older journeys); [photos] is then ignored.
  final bool simulatePhotos;

  /// The visual version to start with when [settings] is not given
  /// (`main.dart` passes [AppDesign.launchDefault]). Switchable at run time
  /// in Settings → Design.
  final AppDesign design;

  /// Opens with the logo animation (`main.dart`).
  final bool launchAnimation;

  @override
  Widget build(BuildContext context) {
    return AppDependencies(
      live: live,
      settings: settings,
      session: session,
      listingApi: listingApi,
      database: database,
      photos: photos,
      simulatePhotos: simulatePhotos,
      design: design,
      child: _RouterApp(initialLocation: initialLocation, launchAnimation: launchAnimation),
    );
  }
}

class _RouterApp extends StatefulWidget {
  const _RouterApp({required this.initialLocation, required this.launchAnimation});
  final String? initialLocation;
  final bool launchAnimation;

  @override
  State<_RouterApp> createState() => _RouterAppState();
}

class _RouterAppState extends State<_RouterApp> {
  /// Null until the first screen is known (saved session still loading).
  GoRouter? _router;
  StreamSubscription<ApiException>? _failures;
  PushInbox? _push;

  /// The first screen is chosen: the launch animation may leave.
  final _opened = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    final live = context.read<LiveBackend?>();
    if (live != null) {
      _startLive(live);
      return;
    }
    final start = widget.initialLocation;
    if (start != null) {
      _router = AppRouter.create(initialLocation: start);
      return;
    }
    // Decide the first screen only once the saved session is loaded, so
    // Welcome never flashes before a signed-in user's Home.
    final session = context.read<SessionController>();
    session.restore().then((_) {
      if (!mounted) return;
      setState(() => _router = AppRouter.create(initialLocation: session.signedIn ? Routes.home : Routes.welcome));
    });
  }

  void _startLive(LiveBackend live) {
    final session = context.read<SessionController>() as LiveSessionController;
    _failures = live.failures.stream.listen((e) => _tell((s) => s.apiError(e)));
    session.addListener(_onSession);
    live.client.onVerificationNeeded = _askVerification;
    context.read<LiveSync?>()!.start().then((_) {
      if (!mounted) return;
      final start = widget.initialLocation ?? Routes.home;
      setState(() => _router = AppRouter.create(initialLocation: start, session: session));
      _opened.value = true;
      _push = live.push..addListener(_openPush);
      _openPush();
    });
  }

  /// A short message above whatever is on the screen.
  void _tell(String Function(AppStrings strings) message) {
    final overlay = _router?.routerDelegate.navigatorKey.currentState?.overlay;
    if (overlay != null) AppToast.show(overlay.context, message(overlay.context.stringsNow), icon: AppIcons.warn, on: overlay);
  }

  void _onSession() {
    final session = context.read<SessionController>() as LiveSessionController;
    if (session.takeSessionExpired()) _tell((s) => s.sessionExpired);
  }

  /// The server refused an action until the address is confirmed: the page
  /// to do it opens by itself, over what was being done.
  void _askVerification() {
    final router = _router;
    if (router == null || router.state.uri.path == Routes.verify) return;
    unawaited(router.push(Routes.verify));
  }

  /// Opens the page of a tapped notification, once somebody is signed in.
  void _openPush() {
    final router = _router;
    if (router == null || !context.read<SessionController>().signedIn) return;
    final data = _push?.takeOpened();
    final route = data == null ? null : PushInbox.routeOf(data);
    if (route != null) WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(router.push(route)));
  }

  @override
  void dispose() {
    _failures?.cancel();
    _push?.removeListener(_openPush);
    _router?.dispose();
    _opened.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.launchAnimation ? LaunchAnimation(ready: _opened, child: _app(context)) : _app(context);

  Widget _app(BuildContext context) {
    final settings = context.watch<AppSettingsController>();
    final arabic = settings.language == AppLanguage.ar;
    final editorial = settings.design.isEditorial;
    final router = _router;
    if (router == null) {
      // A few milliseconds at launch: a plain page in the app's background
      // colour (no Welcome, no Home) while the saved session is read.
      return MaterialApp(
        key: const ValueKey('launch'),
        title: 'Iterra',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(arabic: arabic, editorial: editorial),
        darkTheme: buildDarkTheme(arabic: arabic, editorial: editorial),
        themeMode: settings.themeMode,
        locale: settings.language.locale,
        supportedLocales: [for (final l in AppLanguage.values) l.locale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => Directionality(textDirection: settings.language.direction, child: child ?? const SizedBox.shrink()),
        home: const _LaunchScreen(),
      );
    }
    return MaterialApp.router(
      key: const ValueKey('router'),
      title: 'Iterra',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: buildLightTheme(arabic: arabic, editorial: editorial),
      darkTheme: buildDarkTheme(arabic: arabic, editorial: editorial),
      themeMode: settings.themeMode,
      // The app language also drives Material's own texts (text selection
      // menu, tooltips, date and time formats) and their direction.
      locale: settings.language.locale,
      supportedLocales: [for (final l in AppLanguage.values) l.locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => Directionality(
        textDirection: settings.language.direction,
        child: PlateShimmerScope(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}

/// Shown while the saved session loads: the empty app background.
class _LaunchScreen extends StatelessWidget {
  const _LaunchScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(key: ValueKey('launch-screen'), body: SizedBox.expand());
}
