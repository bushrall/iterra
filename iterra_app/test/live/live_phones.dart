// Runs the complete app, twice, against the real backend code.
//
// [startTestServer] starts iterra_backend/tests/app_test_server.py (the real
// API with a throwaway database and a local stand-in for Cloudinary) and
// [LivePhone] is one phone: the real IterraApp with its real router,
// controllers, repositories, HTTP client and SQLite drafts. Only the gallery
// is replaced, because there is none on the test machine.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:iterra/app/app.dart';
import 'package:iterra/app/live_backend.dart';
import 'package:iterra/app/theme/app_design.dart';
import 'package:iterra/core/l10n/app_language.dart';
import 'package:iterra/core/l10n/app_strings.dart';
import 'package:iterra/core/notifications/push_inbox.dart';
import 'package:iterra/data/local/app_database.dart';
import 'package:iterra/data/local/session_local_data_source.dart';
import 'package:iterra/data/photos/photo_file_store.dart';
import 'package:iterra/data/photos/photo_services.dart';
import 'package:iterra/data/models/new_listing.dart';
import 'package:iterra/data/models/reference_data.dart';
import 'package:iterra/data/models/variant.dart';
import 'package:iterra/data/reference/category_catalog.dart';
import 'package:iterra/data/remote/auth_client.dart';
import 'package:iterra/data/remote/google_accounts.dart';
import 'package:iterra/data/remote/iterra_api.dart';
import 'package:iterra/data/remote/listing_api_service.dart';
import 'package:iterra/data/remote/transient_retry.dart';
import 'package:iterra/features/onboarding/presentation/controllers/session_controller.dart';
import 'package:iterra/features/settings/presentation/controllers/app_settings_controller.dart';
import 'package:iterra/shared/widgets/buttons/app_icon_button.dart';
import 'package:iterra/shared/widgets/inputs/app_text_field.dart';
import 'package:iterra/shared/widgets/layout/pressable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fakes/fake_photo_services.dart';

/// The Python of the backend's virtual environment. Empty: these tests are
/// skipped.
const backendPython = String.fromEnvironment('BACKEND_PYTHON');

/// Set to a folder to keep pictures of the screens on the way.
const captureFolder = String.fromEnvironment('CAPTURE_LIVE');

const password = 'only-for-tests-1';

class TestServer {
  TestServer._(this._process, this.url, this.log);

  final Process _process;
  final String url;
  final StringBuffer log;

  /// [email]: new accounts have to confirm their address.
  static Future<TestServer> start({bool email = false}) async {
    final process = await Process.start(backendPython, ['-m', 'tests.app_test_server', if (email) '--email'], workingDirectory: '../iterra_backend');
    final log = StringBuffer();
    final ready = Completer<String>();
    process.stderr.transform(utf8.decoder).listen(log.write);
    process.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      if (line.startsWith('READY ') && !ready.isCompleted) ready.complete(line.substring(6).trim());
    });
    unawaited(process.exitCode.then((code) {
      if (!ready.isCompleted) ready.completeError(StateError('The test server stopped ($code):\n$log'));
    }));
    final port = await ready.future.timeout(const Duration(seconds: 40));
    return TestServer._(process, 'http://127.0.0.1:$port', log);
  }

  /// Moves the server's clock forward.
  Future<void> skip({double hours = 0, double minutes = 0}) => _post('/_test/clock', {'hours': hours, 'minutes': minutes});

  /// The next photo is stored, but the answer is lost on the way.
  Future<void> loseNextPhotoAnswer() => _post('/_test/photos/fail', {});

  /// Confirms an address without the code.
  Future<void> verify(String email) => _post('/_test/verify', {'email': email});

  /// The newest six-digit code sent to [email].
  Future<String> codeSentTo(String email) async {
    for (var i = 0; i < 40; i++) {
      final answer = await http.get(Uri.parse('$url/_test/emails'));
      final mine = [for (final m in jsonDecode(answer.body) as List) if (m['to'] == email) m['text'] as String];
      if (mine.isNotEmpty) return RegExp(r'\b\d{6}\b').firstMatch(mine.last)!.group(0)!;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    throw StateError('No e-mail to $email');
  }

  Future<void> _post(String path, Object body) async {
    final answer = await http.post(Uri.parse('$url$path'), headers: {'content-type': 'application/json'}, body: jsonEncode(body));
    if (answer.statusCode != 200) throw StateError('$path: ${answer.statusCode}');
  }

  Future<void> stop() async {
    _process.kill();
    await _process.exitCode;
  }
}

/// The phone's connection, which a test can cut.
class Connection extends http.BaseClient {
  final _inner = IOClient(HttpClient()..findProxy = (_) => 'DIRECT');
  bool cut = false;

  /// Every request sent, as "METHOD /path".
  final sent = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (cut) return Future.error(const SocketException('The connection is cut'));
    sent.add('${request.method} ${request.url.path}');
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

class MemoryAccountStore implements AccountStore {
  StoredAccount? saved;

  @override
  Future<StoredAccount?> read() async => saved;
  @override
  Future<void> save(StoredAccount account) async => saved = account;
  @override
  Future<void> clear() async => saved = null;
}

/// Google's own sheet, answered by the test.
class TestGoogle implements GoogleAccounts {
  /// Null: the sheet is closed.
  String? token;
  int asked = 0;

  /// What the server's stand-in for Google reads, see app_test_server.py.
  void choose({required String sub, required String email, String name = 'From Google', bool authoritative = true}) =>
      token = 'test:${jsonEncode({'sub': sub, 'email': email, 'name': name, 'authoritative': authoritative})}';

  @override
  Future<String?> idToken(String clientId) async {
    asked++;
    if (clientId != 'test-client.apps.googleusercontent.com') throw StateError('Another client: $clientId');
    return token;
  }

  @override
  Future<void> forget() async {}
}

class LivePhone {
  LivePhone(this.owner, this.server, {this.language = AppLanguage.en, this.dark = false})
      : _folder = Directory.systemTemp.createTempSync('iterra_phone_');

  final String owner;
  final TestServer server;
  final AppLanguage language;
  final bool dark;
  final Directory _folder;

  /// What stays on the phone when the app is closed.
  final account = MemoryAccountStore();
  late final database = AppDatabase(factory: databaseFactoryFfiNoIsolate, path: '${_folder.path}/iterra.db', seedDemoDrafts: false);

  final gallery = FakePhotoPicker();
  final google = TestGoogle();
  late Connection connection;
  late LiveBackend backend;
  int _launch = 0;

  AppStrings get s => AppStrings(language);
  String get email => '${owner.toLowerCase()}@example.test';
  Key get key => ValueKey('$owner $hashCode $_launch');

  /// The app as `main.dart` starts it. Called again: a new launch.
  Widget launch() {
    _launch++;
    connection = Connection();
    backend = LiveBackend(
      httpClient: connection,
      baseUrl: server.url,
      retry: const RetryPolicy(maxAttempts: 2, pauses: [Duration(milliseconds: 50)]),
      accounts: account,
      push: PushInbox(),
      google: google,
      chatInterval: const Duration(milliseconds: 400),
      syncInterval: const Duration(milliseconds: 1500),
    );
    return RepaintBoundary(
      key: key,
      child: IterraApp(
        live: backend,
        settings: AppSettingsController(language: language, themeMode: dark ? ThemeMode.dark : ThemeMode.light, design: AppDesign.launchDefault),
        database: database,
        photos: PhotoServices(
          picker: gallery,
          files: DevicePhotoFileStore(directory: () async => Directory('${_folder.path}/draft_photos')),
          uploader: backend.uploads,
        ),
      ),
    );
  }

  Finder within(Finder what) => find.descendant(of: find.byKey(key), matching: what);

  /// Texts, whatever their case: the design sets many labels in capitals.
  Finder text(String t) => _texts((x) => x == t.toLowerCase());
  Finder containing(String t) => _texts((x) => x.contains(t.toLowerCase()));

  Finder _texts(bool Function(String) test) =>
      within(find.byWidgetPredicate((w) => w is RichText && test(w.text.toPlainText(includePlaceholders: false).trim().toLowerCase())));

  /// A button without text, by what a screen reader says.
  Finder button(String label) => within(find.byWidgetPredicate((w) => (w is Pressable && w.semanticLabel == label) || (w is AppIconButton && w.semanticLabel == label)));

  /// The text field with this label (or, without a label, this hint).
  Finder field(String label) => within(find.descendant(
      of: find.byWidgetPredicate((w) => w is AppTextField && (w.label == label || w.placeholder == label || w.semanticLabel == label)),
      matching: find.byType(EditableText)));

  BuildContext get context => within(find.byType(Navigator)).evaluate().last;
  T read<T>() => Provider.of<T>(context, listen: false);
  /// The page that is open; empty while the app starts.
  String get location {
    final navigators = within(find.byType(Navigator)).evaluate();
    if (navigators.isEmpty || GoRouter.maybeOf(navigators.last) == null) return '';
    final page = GoRouter.of(context).routerDelegate.currentConfiguration.last;
    return page is ImperativeRouteMatch ? page.matches.uri.path : page.matchedLocation;
  }
  void go(String location) => GoRouter.of(context).go(location);
  void back() => GoRouter.of(context).pop();
  void push(String location) => unawaited(GoRouter.of(context).push(location));

  /// Everything written on the screen, for the message of a failed step.
  String get screen => [
        for (final e in within(find.byType(RichText)).hitTestable().evaluate())
          (e.widget as RichText).text.toPlainText().trim(),
      ].where((t) => t.isNotEmpty).join(' | ');

  /// Publishes an item without going through the pages.
  Future<int> sells(String title, {int price = 4000, int quantity = 1, List<DraftVariant> variants = const [], String category = 'clothing', String section = 'women', String wilaya = 'oran'}) =>
      _publish(backend.listings, title, price, quantity, variants, category, section, wilaya);

  void dispose() {
    try {
      _folder.deleteSync(recursive: true);
    } on FileSystemException {
      // The system empties its temporary folder.
    }
  }
}

Future<int> _publish(ListingApiService listings, String title, int price, int quantity, List<DraftVariant> variants, String category, String section, String wilaya) async => (await listings.createListing(NewListing(
      title: title,
      description: 'For the tests.',
      price: price,
      categoryId: category,
      condition: ItemCondition.good,
      wilayaId: wilaya,
      attributes: CategoryCatalog.write(category, CategoryDetails(subcategoryId: section)),
      variants: [for (final v in variants) (choice: CategoryCatalog.choice(category, v), quantity: v.quantity)],
      sellerId: 'me',
      openToOffers: true,
      photoCount: 1,
      quantity: quantity,
    )))
        .id;

/// Somebody else, using the API directly: for tests about one phone.
class Neighbour {
  Neighbour._(this.name, this.api, this._client, this._listings);

  final String name;
  final IterraApi api;
  final AuthClient _client;
  final HttpListingApiService _listings;

  static Future<Neighbour> join(TestServer server, String name) async {
    final client = AuthClient(Connection());
    final api = IterraApi(client: client, baseUrl: server.url, retry: RetryPolicy.none);
    final account = await api.register(
        email: '${name.toLowerCase()}@example.test', password: password, displayName: name, wilayaId: 'oran', language: 'en');
    client.token = account.token;
    return Neighbour._(name, api, client, HttpListingApiService(client: client, baseUrl: server.url));
  }

  /// Publishes an item and returns its number.
  Future<int> sells(String title, {int price = 4000, int quantity = 1, List<DraftVariant> variants = const [], String category = 'clothing', String section = 'women', String wilaya = 'oran'}) =>
      _publish(_listings, title, price, quantity, variants, category, section, wilaya);

  void leave() => _client.close();
}

/// The phones side by side on one screen, so that both are really running.
class Desk {
  Desk(this.tester, this.phones, {this.phoneSize = const Size(390, 844), this.textScale = 1});

  final WidgetTester tester;
  final List<LivePhone> phones;
  final Size phoneSize;
  final double textScale;
  final Map<LivePhone, Widget> _apps = {};
  static int _pictures = 0;


  Future<void> show() async {
    tester.view.physicalSize = Size(phoneSize.width * phones.length, phoneSize.height) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    for (final p in phones) {
      _apps[p] ??= p.launch();
    }
    await _pump();
  }

  /// Creates the account of [phone] without going through the pages.
  Future<void> join(LivePhone phone) async {
    await isAt(phone, '/welcome');
    final created = await phone.read<SessionController>().createAccount(name: phone.owner, email: phone.email, password: password, language: phone.language.name);
    if (!created) fail('No account for ${phone.owner}');
    await open(phone, '/home');
  }

  Future<void> _pump() => tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Row(children: [
          for (final p in phones)
            SizedBox.fromSize(
              size: phoneSize,
              child: MediaQuery(data: MediaQueryData(size: phoneSize, devicePixelRatio: 2, textScaler: TextScaler.linear(textScale)), child: _apps[p]!),
            ),
        ]),
      ));

  /// Kills the app of [phone] and opens it again.
  Future<void> restart(LivePhone phone) async {
    _apps[phone] = const SizedBox();
    await _pump();
    await wait(300);
    _apps[phone] = phone.launch();
    await _pump();
  }

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await wait(300);
    for (final p in phones) {
      await p.database.close();
      p.dispose();
    }
  }

  Future<void> wait(int milliseconds) async {
    for (var t = 0; t < milliseconds; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> until(LivePhone phone, bool Function() done, String what, {int seconds = 8}) async {
    final end = DateTime.now().add(Duration(seconds: seconds));
    while (!done()) {
      if (DateTime.now().isAfter(end)) {
        await _stop(phone, 'never saw $what');
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    await wait(350);
  }

  Future<Never> _stop(LivePhone phone, String why) async {
    for (final p in phones) {
      await picture(p, 'failed');
    }
    fail([
      '${phone.owner} $why.',
      for (final p in phones) '${p.owner} is at ${p.location}: ${p.screen}',
      'Server: ${phone.server.log}',
    ].join('\n'));
  }

  Future<void> sees(LivePhone phone, String text) =>
      until(phone, () => phone.containing(text).evaluate().isNotEmpty, '"$text"');

  /// Scrolls the page until [text] shows.
  Future<void> finds(LivePhone phone, String text) => _reveal(phone, phone.containing(text), '"$text"');

  /// Opens a page directly, for a part of the way that is not being tested.
  Future<void> open(LivePhone phone, String location) async {
    phone.go(location);
    await isAt(phone, location);
    await wait(400);
  }

  /// The same, above the page that is open.
  Future<void> push(LivePhone phone, String location) async {
    phone.push(location);
    await isAt(phone, location);
    await wait(400);
  }

  Future<void> isAt(LivePhone phone, String location) => until(phone, () => phone.location == location, 'the page $location');

  /// Brings [what] on the screen (scrolling the page if needed) and taps it.
  Future<void> tapOn(LivePhone phone, Finder what, String name) async {
    await _reveal(phone, what, name);
    await tester.tap(what.hitTestable().first);
    await wait(400);
  }

  /// Keeps a finger on [what].
  Future<void> hold(LivePhone phone, Finder what, String name) async {
    await _reveal(phone, what, name);
    await tester.longPress(what.hitTestable().first);
    await wait(500);
  }

  Future<void> tap(LivePhone phone, String text) => tapOn(phone, phone.text(text), '"$text"');

  Future<void> write(LivePhone phone, Finder field, String text) async {
    await _reveal(phone, field, 'the field for "$text"');
    await tester.enterText(field.hitTestable().first, text);
    await wait(150);
  }

  Future<void> _reveal(LivePhone phone, Finder what, String name) async {
    final end = DateTime.now().add(const Duration(seconds: 7));
    while (what.hitTestable().evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) {
        await _stop(phone, 'cannot reach $name');
      }
      if (what.evaluate().isNotEmpty) {
        await Scrollable.ensureVisible(what.evaluate().last, alignment: .5);
        await wait(100);
        if (what.hitTestable().evaluate().isNotEmpty) break;
      }
      final pages = phone.within(find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical)).hitTestable();
      if (pages.evaluate().isNotEmpty) {
        final position = tester.state<ScrollableState>(pages.last).position;
        position.jumpTo(position.pixels >= position.maxScrollExtent ? position.minScrollExtent : (position.pixels + 400).clamp(0, position.maxScrollExtent));
      }
      await wait(100);
    }
  }

  /// Shows the whole page of [phone], one screen after the other.
  Future<void> scrollThrough(LivePhone phone, String name) async {
    final pages = phone.within(find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical)).hitTestable();
    if (pages.evaluate().isEmpty) return;
    final position = tester.state<ScrollableState>(pages.first).position;
    for (var n = 2; n < 12 && position.pixels < position.maxScrollExtent; n++) {
      position.jumpTo((position.pixels + position.viewportDimension * .85).clamp(0, position.maxScrollExtent));
      await wait(200);
      await picture(phone, '${name}_$n');
    }
  }

  /// Keeps a picture of the phone when CAPTURE_LIVE is given.
  Future<void> picture(LivePhone phone, String name) async {
    if (captureFolder.isEmpty) return;
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(phone.key));
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('$captureFolder/${(++_pictures).toString().padLeft(2, '0')}_${phone.owner.toLowerCase()}_$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
  }
}

/// Pictures of the test server's photos instead of Cloudinary's.
void usePhotosOf(TestServer server) => debugNetworkImageHttpClientProvider = () => _PhotoClient(server.url);

class _PhotoClient implements HttpClient {
  _PhotoClient(this._server);
  final String _server;
  final _inner = HttpClient()..findProxy = (_) => 'DIRECT';

  @override
  Future<HttpClientRequest> getUrl(Uri url) => _inner.getUrl(Uri.parse('$_server/_test/photo').replace(queryParameters: {'url': '$url'}));

  @override
  set autoUncompress(bool v) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
