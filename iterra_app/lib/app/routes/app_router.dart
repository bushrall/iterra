import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../features/handover/presentation/screens/camera_denied_screen.dart';
import '../../features/handover/presentation/screens/code_expired_screen.dart';
import '../../features/handover/presentation/screens/enter_code_screen.dart';
import '../../features/handover/presentation/screens/handover_prep_screen.dart';
import '../../features/handover/presentation/screens/handover_success_screen.dart';
import '../../features/handover/presentation/screens/handover_waiting_screen.dart';
import '../../features/handover/presentation/screens/review_screen.dart';
import '../../features/handover/presentation/screens/scan_code_screen.dart';
import '../../features/handover/presentation/screens/show_code_screen.dart';
import '../../features/home/presentation/screens/categories_screen.dart';
import '../../features/home/presentation/screens/collection_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/messages/presentation/controllers/conversations_controller.dart';
import '../../features/messages/presentation/screens/conversation_screen.dart';
import '../../features/messages/presentation/screens/inbox_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/onboarding/presentation/screens/language_pick_screen.dart';
import '../../features/onboarding/presentation/screens/login_screen.dart';
import '../../features/onboarding/presentation/screens/notification_permission_screen.dart';
import '../../features/onboarding/presentation/screens/preferences_screen.dart';
import '../../features/onboarding/presentation/screens/register_screen.dart';
import '../../features/onboarding/presentation/screens/verify_email_screen.dart';
import '../../features/onboarding/presentation/screens/welcome_screen.dart';
import '../../features/product/presentation/screens/gallery_screen.dart';
import '../../features/product/presentation/screens/product_screen.dart';
import '../../features/product/presentation/screens/report_sent_screen.dart';
import '../../features/product/presentation/screens/seller_profile_screen.dart';
import '../../features/profile/presentation/screens/me_screen.dart';
import '../../features/profile/presentation/screens/transactions_screen.dart';
import '../../features/saved/presentation/screens/reservation_screen.dart';
import '../../features/saved/presentation/screens/saved_screen.dart';
import '../../features/search/presentation/screens/results_screen.dart';
import '../../features/search/presentation/screens/search_screen.dart';
import '../../features/sell/presentation/screens/published_screen.dart';
import '../../features/sell/presentation/screens/sell_category_screen.dart';
import '../../features/sell/presentation/screens/sell_form_screen.dart';
import '../../features/sell/presentation/screens/upload_screen.dart';
import '../../features/settings/presentation/screens/blocked_people_screen.dart';
import '../../features/settings/presentation/screens/language_settings_screen.dart';
import '../../features/settings/presentation/screens/notification_settings_screen.dart';
import '../../features/settings/presentation/screens/privacy_settings_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/system/presentation/screens/network_error_screen.dart';
import '../../features/system/presentation/screens/states_screen.dart';
import '../../editorial/designed.dart';
import '../../editorial/screens/discovery/ed_categories_screen.dart';
import '../../editorial/screens/discovery/ed_results_screen.dart';
import '../../editorial/screens/discovery/ed_search_screen.dart';
import '../../editorial/screens/home/ed_home_screen.dart';
import '../../editorial/screens/messages/ed_inbox_screen.dart';
import '../../editorial/screens/onboarding/ed_welcome_screen.dart';
import '../../editorial/screens/product/ed_seller_screen.dart';
import '../../editorial/screens/profile/ed_me_screen.dart';
import '../../editorial/screens/saved/ed_saved_screen.dart';
import '../../editorial/screens/sell/ed_sell_category_screen.dart';
import '../../editorial/screens/sell/ed_sell_form_screen.dart';
import '../../editorial/screens/product/ed_gallery_screen.dart';
import '../../editorial/screens/product/ed_product_screen.dart';
import '../../editorial/widgets/ed_navigation.dart';
import '../../editorial/screens/discovery/ed_collection_screen.dart';
import '../../editorial/screens/discovery/ed_picked_screen.dart';
import '../../editorial/screens/discovery/ed_similar_screen.dart';
import '../../editorial/screens/handover/ed_handover_screens.dart';
import '../../editorial/screens/messages/ed_conversation_screen.dart';
import '../../editorial/screens/moderation/ed_decisions_screen.dart';
import '../../editorial/screens/moderation/ed_moderation_desk.dart';
import '../../editorial/screens/moderation/ed_moderation_screens.dart';
import '../../editorial/screens/onboarding/ed_auth_screens.dart';
import '../../editorial/screens/onboarding/ed_identity_screens.dart';
import '../../editorial/screens/onboarding/ed_onboarding_steps.dart';
import '../../editorial/screens/profile/ed_account_screens.dart';
import '../../editorial/screens/saved/ed_reservation_screen.dart';
import '../../editorial/screens/saved/ed_requests_screen.dart';
import '../../editorial/screens/sell/ed_publish_screens.dart';
import '../../editorial/screens/settings/ed_settings_screens.dart';
import '../../editorial/screens/system/ed_system_screens.dart';
import '../../features/onboarding/presentation/controllers/session_controller.dart';
import 'main_shell.dart';
import 'route_names.dart';
import '../../editorial/screens/profile/ed_edit_account_screens.dart';
import '../../editorial/screens/product/ed_edit_listing_screen.dart';
import '../../editorial/screens/product/ed_stock_screen.dart';

/// The application's navigation map (go_router).
///
/// * Screens that exist in both designs are wrapped in [Designed]: the
///   original MVP screen and its editorial counterpart share the route,
///   its parameters and every controller.
///
/// * The five dock tabs live in a [StatefulShellRoute] so each keeps its
///   own stack and scroll position.
/// * Every other screen is a full-screen route pushed above the dock.
/// * Bottom sheets are not routes; they are opened with `showAppSheet`.
abstract final class AppRouter {
  /// Pages that need no account.
  static const _open = {Routes.welcome, Routes.register, Routes.login, '/forgot-password', Routes.linkGoogle, Routes.terms, Routes.privacy};

  /// With a [session] (the live app), everything else needs somebody signed
  /// in: signing out, or a session ended by the server, leads to Welcome.
  static GoRouter create({String initialLocation = Routes.welcome, SessionController? session}) => GoRouter(
        navigatorKey: GlobalKey<NavigatorState>(debugLabel: 'root'),
        initialLocation: initialLocation,
        refreshListenable: session == null ? null : _SignInChanges(session),
        redirect: session == null
            ? null
            : (_, state) {
                final path = state.uri.path;
                if (!session.signedIn) return _open.contains(path) ? null : Routes.welcome;
                // The handover needs no camera.
                return switch (path) {
                  Routes.handoverScan || Routes.handoverCameraDenied => Routes.handoverEnterCode,
                  Routes.handoverWaiting || Routes.states => Routes.home,
                  _ => null,
                };
              },
        routes: [
          // ── onboarding ──
          GoRoute(path: Routes.welcome, builder: (_, _) => const Designed(legacy: WelcomeScreen(), editorial: EdWelcomeScreen())),
          GoRoute(path: Routes.languagePick, builder: (_, _) => const Designed(legacy: LanguagePickScreen(), editorial: EdLanguagePickScreen())),
          GoRoute(path: Routes.register, builder: (_, _) => const Designed(legacy: RegisterScreen(), editorial: EdRegisterScreen())),
          GoRoute(
            path: Routes.verify,
            builder: (_, s) => session == null
                ? const Designed(legacy: VerifyEmailScreen(), editorial: EdVerifyEmailScreen())
                : EdConfirmEmailScreen(isNew: s.uri.queryParameters['new'] == '1'),
          ),
          if (session != null) ...[
            GoRoute(path: '/forgot-password', builder: (_, s) => EdForgotPasswordScreen(email: s.uri.queryParameters['email'] ?? '')),
            GoRoute(path: Routes.linkGoogle, builder: (_, _) => const EdLinkGoogleScreen()),
          ],
          GoRoute(
            path: Routes.login,
            builder: (_, s) => Designed(
              legacy: LoginScreen(showError: s.uri.queryParameters['error'] == '1'),
              editorial: EdLoginScreen(showError: s.uri.queryParameters['error'] == '1'),
            ),
          ),
          GoRoute(path: Routes.preferences, builder: (_, _) => const Designed(legacy: PreferencesScreen(), editorial: EdPreferencesScreen())),
          GoRoute(path: Routes.notificationPermission, builder: (_, _) => const Designed(legacy: NotificationPermissionScreen(), editorial: EdNotificationPermissionScreen())),

          GoRoute(path: Routes.picked, builder: (_, _) => const EdPickedScreen()),

          // ── dock tabs ──
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => Designed(legacy: MainShell(shell: shell), editorial: EdMainShell(shell: shell)),
            branches: [
              StatefulShellBranch(routes: [GoRoute(path: Routes.home, builder: (_, _) => const Designed(legacy: HomeScreen(), editorial: EdHomeScreen()))]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: Routes.saved,
                  builder: (_, s) => Designed(
                    legacy: SavedScreen(initialTab: SavedTab.fromName(s.uri.queryParameters['tab']), previewEmpty: s.uri.queryParameters['empty'] == '1'),
                    editorial: EdSavedScreen(initialTab: SavedTab.fromName(s.uri.queryParameters['tab']), previewEmpty: s.uri.queryParameters['empty'] == '1'),
                  ),
                ),
              ]),
              StatefulShellBranch(routes: [GoRoute(path: Routes.sell, builder: (_, _) => const Designed(legacy: SellCategoryScreen(), editorial: EdSellCategoryScreen()))]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: Routes.inbox,
                  builder: (_, s) => Designed(
                    legacy: InboxScreen(initialTab: _inboxTab(s.uri.queryParameters['tab'])),
                    editorial: EdInboxScreen(initialTab: _inboxTab(s.uri.queryParameters['tab'])),
                  ),
                ),
              ]),
              StatefulShellBranch(routes: [
                GoRoute(
                  path: Routes.me,
                  builder: (_, s) => Designed(
                    legacy: MeScreen(initialTab: MeTab.fromName(s.uri.queryParameters['tab'])),
                    editorial: EdMeScreen(initialTab: MeTab.fromName(s.uri.queryParameters['tab'])),
                  ),
                ),
              ]),
            ],
          ),

          // ── discovery ──
          GoRoute(
            path: Routes.search,
            builder: (_, s) => Designed(
              legacy: SearchScreen(returnToResults: s.uri.queryParameters['from'] == 'results'),
              editorial: EdSearchScreen(returnToResults: s.uri.queryParameters['from'] == 'results'),
            ),
          ),
          GoRoute(
            path: Routes.results,
            builder: (_, s) => Designed(
              legacy: ResultsScreen(gridLayout: s.uri.queryParameters['layout'] != 'list'),
              editorial: EdResultsScreen(gridLayout: s.uri.queryParameters['layout'] != 'list'),
            ),
          ),
          GoRoute(path: Routes.categories, builder: (_, _) => const Designed(legacy: CategoriesScreen(), editorial: EdCategoriesScreen())),
          GoRoute(
            path: '/collection/:kind',
            builder: (_, s) => Designed(
              legacy: CollectionScreen(kind: CollectionKind.fromName(s.pathParameters['kind'])),
              editorial: EdCollectionScreen(kind: CollectionKind.fromName(s.pathParameters['kind'])),
            ),
          ),

          // ── product ──
          GoRoute(
            path: '/product/:id',
            builder: (_, s) => Designed(
              key: ValueKey(s.pathParameters['id']),
              legacy: ProductScreen(listingId: s.pathParameters['id']!),
              editorial: EdProductScreen(listingId: s.pathParameters['id']!),
            ),
            routes: [
              if (session != null) GoRoute(path: 'edit', builder: (_, s) => EdEditListingScreen(listingId: s.pathParameters['id']!)),
              if (session != null) GoRoute(path: 'stock', builder: (_, s) => EdStockScreen(listingId: s.pathParameters['id']!)),
              GoRoute(path: 'similar', builder: (_, s) => EdSimilarScreen(listingId: s.pathParameters['id']!)),
              GoRoute(
                path: 'gallery',
                builder: (_, s) => Designed(
                  legacy: GalleryScreen(
                    listingId: s.pathParameters['id']!,
                    initialIndex: int.tryParse(s.uri.queryParameters['photo'] ?? '') ?? 0,
                  ),
                  editorial: EdGalleryScreen(
                    listingId: s.pathParameters['id']!,
                    initialIndex: int.tryParse(s.uri.queryParameters['photo'] ?? '') ?? 0,
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/seller/:id',
            builder: (_, s) => Designed(key: ValueKey(s.pathParameters['id']), legacy: SellerProfileScreen(userId: s.pathParameters['id']!), editorial: EdSellerScreen(userId: s.pathParameters['id']!)),
          ),
          GoRoute(path: Routes.reportSent, builder: (_, _) => const Designed(legacy: ReportSentScreen(), editorial: EdReportSentScreen())),
          GoRoute(path: '/legal/:doc', builder: (_, s) => EdLegalScreen(doc: LegalDoc.fromName(s.pathParameters['doc']))),

          // ── sell ──
          GoRoute(path: Routes.sellForm, builder: (_, _) => const Designed(legacy: SellFormScreen(), editorial: EdSellFormScreen())),
          GoRoute(path: Routes.sellUpload, builder: (_, _) => const Designed(legacy: UploadScreen(), editorial: EdUploadScreen())),
          GoRoute(path: Routes.sellPublished, builder: (_, _) => const Designed(legacy: PublishedScreen(), editorial: EdPublishedScreen())),

          // ── messages & deals ──
          GoRoute(
            path: '/chat/:id',
            builder: (_, s) => Designed(
              key: ValueKey(s.pathParameters['id']),
              legacy: ConversationScreen(conversationId: s.pathParameters['id']!),
              editorial: EdConversationScreen(conversationId: s.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/reservation/:id',
            builder: (_, s) => Designed(
              key: ValueKey(s.pathParameters['id']),
              legacy: ReservationScreen(listingId: s.pathParameters['id']!),
              editorial: EdReservationScreen(listingId: s.pathParameters['id']!),
            ),
          ),

          GoRoute(path: Routes.reservationRequests, builder: (_, _) => const EdReservationRequestsScreen()),

          // ── verified handover ──
          GoRoute(path: Routes.handover, builder: (_, _) => const Designed(legacy: HandoverPrepScreen(), editorial: EdHandoverPrepScreen())),
          GoRoute(path: Routes.handoverShowCode, builder: (_, _) => const Designed(legacy: ShowCodeScreen(), editorial: EdShowCodeScreen())),
          GoRoute(path: Routes.handoverScan, builder: (_, _) => const Designed(legacy: ScanCodeScreen(), editorial: EdScanCodeScreen())),
          GoRoute(path: Routes.handoverEnterCode, builder: (_, _) => const Designed(legacy: EnterCodeScreen(), editorial: EdEnterCodeScreen())),
          GoRoute(path: Routes.handoverCameraDenied, builder: (_, _) => const Designed(legacy: CameraDeniedScreen(), editorial: EdCameraDeniedScreen())),
          GoRoute(path: Routes.handoverWaiting, builder: (_, _) => const Designed(legacy: HandoverWaitingScreen(), editorial: EdHandoverWaitingScreen())),
          GoRoute(path: Routes.handoverSuccess, builder: (_, _) => const Designed(legacy: HandoverSuccessScreen(), editorial: EdHandoverSuccessScreen())),
          GoRoute(path: Routes.handoverExpired, builder: (_, _) => const Designed(legacy: CodeExpiredScreen(), editorial: EdCodeExpiredScreen())),
          GoRoute(path: Routes.review, builder: (_, _) => const Designed(legacy: ReviewScreen(), editorial: EdReviewScreen())),

          // ── account ──
          GoRoute(path: Routes.transactions, builder: (_, _) => const Designed(legacy: TransactionsScreen(), editorial: EdTransactionsScreen())),
          GoRoute(path: Routes.notifications, builder: (_, _) => const Designed(legacy: NotificationsScreen(), editorial: EdNotificationsScreen())),
          GoRoute(path: Routes.settings, builder: (_, _) => const Designed(legacy: SettingsScreen(), editorial: EdSettingsScreen())),
          GoRoute(path: Routes.settingsLanguage, builder: (_, _) => const Designed(legacy: LanguageSettingsScreen(), editorial: EdLanguageSettingsScreen())),
          GoRoute(path: Routes.settingsNotifications, builder: (_, _) => const Designed(legacy: NotificationSettingsScreen(), editorial: EdNotificationSettingsScreen())),
          GoRoute(path: Routes.settingsPrivacy, builder: (_, _) => const Designed(legacy: PrivacySettingsScreen(), editorial: EdPrivacySettingsScreen())),
          GoRoute(path: Routes.blocked, builder: (_, _) => const Designed(legacy: BlockedPeopleScreen(), editorial: EdBlockedPeopleScreen())),

          // ── account changes, on the backend only ──
          if (session != null) ...[
            GoRoute(path: Routes.editProfile, builder: (_, _) => const EdEditProfileScreen()),
            GoRoute(path: Routes.changePassword, builder: (_, _) => const EdChangePasswordScreen()),
            GoRoute(path: Routes.deleteAccount, builder: (_, _) => const EdDeleteAccountScreen()),
            GoRoute(
              path: Routes.moderation,
              builder: (_, _) => const EdModerationDeskScreen(),
              routes: [
                GoRoute(path: 'reports', builder: (_, s) => EdModerationScreen(status: s.uri.queryParameters['status'])),
                GoRoute(
                  path: 'appeals',
                  builder: (_, _) => const EdAppealsScreen(),
                  routes: [GoRoute(path: ':id', builder: (_, s) => EdAppealScreen(appealId: int.tryParse(s.pathParameters['id']!) ?? 0))],
                ),
                GoRoute(path: 'log', builder: (_, _) => const EdModerationLogScreen()),
                GoRoute(path: ':id', builder: (_, s) => EdModerationReportScreen(reportId: int.tryParse(s.pathParameters['id']!) ?? 0)),
              ],
            ),
            GoRoute(path: Routes.decisions, builder: (_, _) => const EdDecisionsScreen()),
          ],

          // ── system states ──
          GoRoute(path: Routes.states, builder: (_, _) => const Designed(legacy: StatesScreen(), editorial: EdStatesScreen())),
          GoRoute(path: Routes.networkError, builder: (_, _) => const Designed(legacy: NetworkErrorScreen(), editorial: EdNetworkErrorScreen())),
        ],
        errorBuilder: (_, _) => const Designed(legacy: NetworkErrorScreen(), editorial: EdNetworkErrorScreen()),
      );

  static InboxTab _inboxTab(String? name) =>
      InboxTab.values.firstWhere((t) => t.name == name, orElse: () => InboxTab.buying);
}

/// Tells the router when somebody signs in or out, and only then. Checking
/// the pages again on every change of the session (a new rating, a saved
/// profile) could bring back a page that is being closed at that moment.
class _SignInChanges extends ChangeNotifier {
  _SignInChanges(this._session) : _signedIn = _session.signedIn {
    _session.addListener(_check);
  }

  final SessionController _session;
  bool _signedIn;

  void _check() {
    if (_session.signedIn == _signedIn) return;
    _signedIn = _session.signedIn;
    notifyListeners();
  }
}
