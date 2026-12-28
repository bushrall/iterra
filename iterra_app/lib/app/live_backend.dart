import 'package:http/http.dart' as http;

import '../core/notifications/phone_notifications.dart';
import '../core/notifications/push_inbox.dart';
import '../data/local/session_local_data_source.dart';
import '../data/remote/account_dto.dart';
import '../data/remote/action_failures.dart';
import '../data/remote/auth_client.dart';
import '../data/remote/google_accounts.dart';
import '../data/remote/image_upload_api.dart';
import '../data/remote/iterra_api.dart';
import '../data/remote/listing_api_service.dart';
import '../data/remote/transient_retry.dart';

/// The connection of the app to the Iterra backend: one HTTP client with
/// the session token, shared by every service.
class LiveBackend {
  /// The parameters are for tests; the app uses none of them.
  LiveBackend({
    http.Client? httpClient,
    String? baseUrl,
    RetryPolicy retry = RetryPolicy.coldStart,
    this.accounts = const SecureAccountStore(),
    PushInbox? push,
    PhoneNotifications? phone,
    GoogleAccounts? google,
    this.chatInterval = const Duration(seconds: 4),
    this.syncInterval = const Duration(seconds: 30),
  })  : client = AuthClient(httpClient),
        push = push ?? PushInbox.instance,
        phone = phone ?? PhoneNotifications(),
        google = google ?? GoogleAccounts() {
    api = IterraApi(client: client, baseUrl: baseUrl, retry: retry);
    listings = HttpListingApiService(client: client, baseUrl: baseUrl, retry: retry);
    uploads = HttpImageUploadApi(client: client, baseUrl: baseUrl);
  }

  final AuthClient client;
  final AccountIds ids = AccountIds();
  final AccountStore accounts;
  final ActionFailures failures = ActionFailures();
  final PushInbox push;

  /// Whether the phone lets Iterra show notifications.
  final PhoneNotifications phone;
  final GoogleAccounts google;
  late final IterraApi api;
  late final ListingApiService listings;
  late final ImageUploadApi uploads;

  /// How often an open chat, and everything else, ask for news.
  final Duration chatInterval;
  final Duration syncInterval;

  void close() {
    failures.close();
    phone.dispose();
    client.close();
  }
}
