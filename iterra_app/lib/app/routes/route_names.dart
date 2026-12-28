/// Every route path of the app in one place. Use these constants with
/// `context.go(...)` / `context.push(...)` instead of string literals.
abstract final class Routes {
  // Onboarding
  static const welcome = '/welcome';
  static const languagePick = '/onboarding/language';
  static const register = '/register';
  static const verify = '/verify';
  static const login = '/login';
  static String forgotPassword([String email = '']) => Uri(path: '/forgot-password', queryParameters: email.isEmpty ? null : {'email': email}).toString();
  static const linkGoogle = '/link-google';

  /// The code screen as a step of the registration.
  static const verifyNew = '/verify?new=1';
  static const preferences = '/onboarding/preferences';
  static const notificationPermission = '/onboarding/notifications';

  // Dock tabs (keep their state while switching)
  static const home = '/home';
  static const saved = '/saved';
  static const sell = '/sell';
  static const inbox = '/inbox';
  static const me = '/me';

  // Discovery
  static const search = '/search';
  static const searchFromResults = '/search?from=results';
  static const results = '/results';
  static const categories = '/categories';
  static String collection(String kind) => '/collection/$kind';

  // Product
  static String product(String id) => '/product/$id';
  static String gallery(String id, [int index = 0]) => '/product/$id/gallery?photo=$index';
  static String stock(String id) => '/product/$id/stock';
  static String similar(String id) => '/product/$id/similar';
  static const picked = '/picked';
  static String editListing(String id) => '/product/$id/edit';
  static String seller(String userId) => '/seller/$userId';

  // Sell
  static const sellForm = '/sell/form';
  static const sellUpload = '/sell/upload';
  static const sellPublished = '/sell/published';

  // Messages & deals
  static String conversation(String id) => '/chat/$id';
  static String reservation(String listingId) => '/reservation/$listingId';
  static const reservationRequests = '/reservation-requests';

  // Verified handover
  static const handover = '/handover';
  static const handoverShowCode = '/handover/code';
  static const handoverScan = '/handover/scan';
  static const handoverEnterCode = '/handover/enter';
  static const handoverCameraDenied = '/handover/camera-denied';
  static const handoverWaiting = '/handover/waiting';
  static const handoverSuccess = '/handover/success';
  static const handoverExpired = '/handover/expired';
  static const review = '/review';

  // Account
  static const transactions = '/transactions';
  static const notifications = '/notifications';
  static const settings = '/settings';
  static const settingsLanguage = '/settings/language';
  static const settingsNotifications = '/settings/notifications';
  static const settingsPrivacy = '/settings/privacy';
  static const blocked = '/settings/blocked';
  static const editProfile = '/settings/profile';
  static const changePassword = '/settings/password';
  static const deleteAccount = '/settings/delete-account';
  static const reportSent = '/report-sent';

  // Moderators only (the backend refuses everybody else)
  static const moderation = '/moderation';
  static String moderationReport(int id) => '/moderation/$id';
  static String moderationReports([String? status]) => status == null ? '/moderation/reports' : '/moderation/reports?status=$status';
  static const moderationAppeals = '/moderation/appeals';
  static String moderationAppeal(int id) => '/moderation/appeals/$id';
  static const moderationLog = '/moderation/log';
  static const decisions = '/settings/decisions';

  /// Terms of Service and Privacy Policy pages.
  static const terms = '/legal/terms';
  static const privacy = '/legal/privacy';

  // System states
  static const states = '/states';
  static const networkError = '/network-error';
}
