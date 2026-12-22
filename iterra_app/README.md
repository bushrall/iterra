# Iterra · Flutter MVP

Iterra is an **Android** app: a second-hand marketplace for Algeria. Browse pre-loved items near you, chat and negotiate, reserve, meet, and confirm the exchange in person with a one-time **verified handover** code. Prices are in DZD. The app is in English, French and Arabic (right-to-left) and has light and dark themes.

Everything shared between people comes from the Iterra server (`iterra_backend/`, next to this folder): accounts, listings, photos, chat, offers, reservations, handovers, reviews and notifications. The original in-memory demo data remains for the older tests and the screenshots only. See [16. Backend connection](#16-backend-connection) and [`../docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md).

---

## Contents

1. [Project overview](#1-project-overview)
2. [Folder structure](#2-folder-structure)
3. [How to run the project](#3-how-to-run-the-project)
4. [Where to change colors](#4-where-to-change-colors)
5. [Where to change typography](#5-where-to-change-typography)
6. [Where to change spacing, radius, sizes and motion](#6-where-to-change-spacing-radius-sizes-and-motion)
7. [Where to change themes (light and dark)](#7-where-to-change-themes-light-and-dark)
8. [Reusable components](#8-reusable-components)
9. [Screens](#9-screens)
10. [Dummy data](#10-dummy-data)
11. [Navigation](#11-navigation)
12. [State management](#12-state-management)
13. [How to add a new screen](#13-how-to-add-a-new-screen)
14. [How to add a new component](#14-how-to-add-a-new-component)
15. [Testing and screenshots](#15-testing-and-screenshots)
16. [Backend connection](#16-backend-connection)
17. [Local database (drafts)](#17-local-database-drafts)
18. [Product photos](#18-product-photos)
19. [Editorial design (redesign) and switching designs](#19-editorial-design-redesign-and-switching-designs)

---

## 1. Project overview

| | |
|---|---|
| Framework | Flutter 3.50 · Dart 3.14 · Material 3 (`material_ui` package) |
| Packages | `provider` (state), `flutter_bloc` (listing Cubit), `go_router` (navigation), `flutter_svg` (icon set), `http` (backend calls) |
| Data | The Iterra backend (FastAPI; SQLite locally, Supabase PostgreSQL when deployed). On the phone: drafts in SQLite, session and settings in `shared_preferences` |
| Languages | English, French, Arabic (RTL). Switch on the welcome screen, during onboarding or in **Me → ⚙ Settings → Language** |
| Themes | Light and dark. Switch in **Settings → Appearance** |
| Platform | Android only: the project has no iOS or web target and no Apple sign-in. Android page transitions with predictive back |

**Demo mode** (`IterraApp()` without `live`, used by the older tests and the screenshots; the installed app has no demo account)

| What | Value |
|---|---|
| Log in | `meriem.a@mail.dz` / `secondlife` (3 wrong passwords lock the form) |
| Email verification code (registration) | `482917` |
| Handover code (type the code) | `482913` (anything else counts as a wrong attempt) |

Main journeys, as designed. In the live app the e-mail code, Google sign-in, QR code and simulated states are not shown:

- **Onboarding**: welcome → register (validated form, password strength) or continue with Google → email code → language → preferences → notification permission → home. Or log in with the demo account.
- **Discover**: home feed with featured rail, "Why these?" explanation, categories, collections, search with recent and saved searches, filters (live result count), sort, grid or list results, empty results.
- **Product**: photo pager and full-screen gallery, favourite, price check, seller profile, make an offer, report a listing, block a person. Reserved and sold items disable the right actions.
- **Sell**: pick a category → a form that changes per category, with validation, price guidance, a duplicate-photo warning, autosave, drafts → background upload that waits while offline, can fail and retry → published.
- **Messages and deals**: inbox tabs (buying, selling, offers), negotiation with offers, counteroffers, accept or decline, reservation, meeting suggestions, expired offers, blocked users.
- **Verified handover**: preparation → show the QR code and number (counts down) or scan, or type the code (wrong code, locked out, camera denied) → waiting → confirmed → rate the other person.
- **Saved**: favourites (swipe to remove), saved searches with alerts, reservations with deadlines, reservation detail and expiry.
- **Me**: dashboard with active, reserved, sold and draft listings, transactions ledger, notifications, settings (language, notifications and the "denied" state, privacy, blocked people, appearance, data saver, log out, delete account).
- **System states**: **Settings → App states** opens an index of 18 edge states (loading, offline, upload pending or failed, network error, empty results, empty favourites, permissions denied, expiries, invalid code, form error, success, disabled and sold items). Each one opens in its real screen. **Settings → Simulate offline** turns the offline mode on and off, and tapping the "Offline" strip reconnects.

## 2. Folder structure

The code is organised by feature. Each feature keeps its own screens, widgets and controllers, and everything shared lives in `app/`, `core/`, `shared/` and `data/`.

```
lib/
├── main.dart                     # runApp(IterraApp(live: LiveBackend()))
├── app/
│   ├── app.dart                  # IterraApp: dependencies, theme, language + direction, router
│   ├── app_dependencies.dart     # creates repositories + controllers, exposes them with provider
│   ├── app_mode.dart             # context.isLive: server or demo data
│   ├── live_sync.dart            # keeps chat, notifications and the feed up to date
│   ├── routes/
│   │   ├── route_names.dart      # every path as a constant (Routes.home, Routes.product(id) …)
│   │   ├── app_router.dart       # the go_router map
│   │   └── main_shell.dart       # the floating dock around the 5 tab branches
│   └── theme/
│       ├── app_colors.dart       # palette + semantic colour tokens (light & dark) + overlays
│       ├── app_typography.dart   # font families + named text styles
│       ├── app_spacing.dart      # spacing scale
│       ├── app_radius.dart       # corner radii
│       ├── app_dimensions.dart   # control heights, icon sizes, layout sizes
│       ├── app_shadows.dart      # elevation recipes
│       ├── app_gradients.dart    # gradients (plum CTA, silver key …)
│       ├── app_motion.dart       # durations, curves, reduced-motion helper
│       ├── app_theme.dart        # builds ThemeData from the tokens
│       ├── light_theme.dart / dark_theme.dart
│       └── theme_context.dart    # context.colors, context.text, context.isDark
├── core/
│   ├── config/api_config.dart    # backend base URL (--dart-define=API_BASE_URL), timeout
│   ├── icons/app_icons.dart      # the icon set (SVG paths) + AppIcon widget
│   ├── l10n/                     # AppLanguage, AppStrings, LocalizedText, strings/<feature>_strings.dart
│   └── utils/                    # formatters (DZD amounts, catalogue Nº, countdown), validators
├── data/
│   ├── models/                   # Listing, Conversation, ChatMessage, Reservation, NotificationItem …
│   ├── mock/                     # demo data (tests and screenshots only)
│   ├── remote/                   # IterraApi, ListingApiService, AuthClient, DTOs, ApiException
│   └── repositories/             # listings (backend + mock), users, conversations, activity, reference
├── features/
│   ├── onboarding/ home/ search/ product/ sell/ messages/ handover/
│   ├── saved/ profile/ notifications/ settings/ system/
│   │   └── presentation/{screens,widgets,controllers}
│   ├── listings/logic/           # ListingCubit + ListingState (Sprint 1)
│   └── sell/domain/sell_form_config.dart   # which fields each category asks for
└── shared/widgets/
    ├── buttons/  cards/  dialogs/  feedback/  indicators/
    ├── inputs/   layout/  navigation/
test/
├── flutter_test_config.dart      # loads the real fonts for every test
├── helpers.dart                  # boots the app in a phone-sized viewport
├── fakes/                        # in-memory backend for tests
├── live/                         # the complete app against the real backend code
├── unit/                         # formatters, validators, strings, controllers, API, cubit
├── widget/                       # journeys + every system state
└── screenshots/                  # the screenshot capture harness
screenshots/
└── editorial/{light,dark}/NN_name.png   # captures of the editorial design
```

## 3. How to run the project

Requirements: Flutter **3.50** or newer (Dart 3.14). For Android you need the Android SDK and an emulator or a device.

```bash
flutter pub get
flutter analyze            # expected: No issues found!
flutter test               # unit + widget tests

flutter run                # on an Android emulator; backend at http://10.0.2.2:8000 by default
flutter run --dart-define=API_BASE_URL=https://iterra-sprint1.onrender.com   # deployed backend
```

To build the APK against the deployed backend, use `scripts/build_deployed_apk.ps1` (see [16. Backend connection](#16-backend-connection)).

On first launch the app opens the welcome screen; after a sign-in, the saved session opens Home directly.

## 4. Where to change colors

Everything is in **`lib/app/theme/app_colors.dart`**. No widget declares its own colour.

- `AppPalette`: the raw brand colours (Plum Noir `plum`, Cool Blue `coolBlue`, the inks, snow and night greys, the silver gradient stops).
- `AppColorTokens`: the semantic tokens every widget uses (`background`, `surface`, `textPrimary`, `primary`, `onPrimary`, `success`, `reserved`, `offer`, `error`, `dock`, `badge`, `toast` …). There is a `light` and a `dark` instance. Change a token there and every screen follows.
- `CategoryTint`: the soft gradient of each category plate.
- `NightColors`: the always-dark surfaces (handover and photo gallery).
- `ChatColors`: the chat screen, with a `light` and a `dark` instance so conversations follow the app theme.
- `LoginColors`: the photo-backed log-in screen.
- `AppOverlays`: translucent overlays used by a few components (dock, sheens, glass chips, shadows).

In widgets, read colours with `context.colors.textPrimary` and so on.

## 5. Where to change typography

**`lib/app/theme/app_typography.dart`**

- `AppFonts`: the font families. Arimo is used for UI and headings (a free, metric-compatible stand-in for Helvetica Neue), Instrument Serif italic for the accent phrase, Doto for the dot-matrix numerals (prices, codes, counts), and IBM Plex Sans Arabic and Noto Naskh Arabic for Arabic. The font files are in `assets/fonts/` and declared in `pubspec.yaml`.
- `AppTextStyles`: the named styles (`display1`, `display2`, `title1…3`, `body`, `small`, `caption`, `meta`, `button`, `price`, `priceXL`, `numeric`, `statValue` …). Sizes, weights, line heights and tracking are set here once. Arabic gets its own sizes and line heights automatically.

In widgets: `context.text.title2`, `t.accentOf(style)` for the accent phrase, `t.numOf(style)` for numerals. A heading such as `'Featured *this week*'` is drawn by `AccentText`, which sets the part between asterisks in the accent face.

## 6. Where to change spacing, radius, sizes and motion

| File | What it holds |
|---|---|
| `app_spacing.dart` | `AppSpacing.xs … huge`, `screen` (side gutter), `section`, `card`, `sheet` |
| `app_radius.dart` | `AppRadius.sm`, `input`, `tile`, `card`, `panel`, `pill` … |
| `app_dimensions.dart` | button, input and search heights, icon button sizes, dock size and clearance, gallery and map heights |
| `app_shadows.dart` | card, raised, directional and promo shadows |
| `app_gradients.dart` | plum CTA, silver sell key, promo |
| `app_motion.dart` | durations (press, fast, medium, toast, shimmer), curves, press scale, and `AppMotion.of(context, d)`, which returns zero when the phone asks for reduced motion |

## 7. Where to change themes (light and dark)

- `light_theme.dart` and `dark_theme.dart` call `AppTheme.build` in `app_theme.dart` with the light or dark `AppColorTokens`. `app_theme.dart` maps the tokens onto Material 3 (`ColorScheme`, text theme, inputs, switches, sliders, dialogs, sheets, page transitions) and registers `AppColorTokens` and `AppTextStyles` as theme extensions.
- The current theme mode is held in `AppSettingsController.themeMode` (`lib/features/settings/presentation/controllers/app_settings_controller.dart`). It starts light. Change the default there, or use `ThemeMode.system` to follow the phone.

## 8. Reusable components

All in `lib/shared/widgets/`.

| Folder | Components |
|---|---|
| `buttons/` | `AppButton` (`.primary`, `.commit` with the round arrow key, `.secondary`, `.text`, destructive, loading, sizes), `AppIconButton` (surface, glass, solid), `AppLinkButton`, `FavouriteButton` |
| `cards/` | `ListingTile` (feed tile), `ListingGridRow` (two-column row), `HeroListingCard`, `RailCard`, `CatalogueLine`, `ListingRowCard`, `ListingChip`, `CategoryKey`, `AppCard`, `SpecList`, `StatGrid`, `ListRow` |
| `dialogs/` | `showAppSheet` + `AppSheetFrame`, `showConfirmSheet`, `showConfirmDialog`, `showChoiceSheet`, `showWilayaSheet` |
| `feedback/` | `AppToast`, `AppBanner` (neutral, info, warning, success), `StateView` (empty, error and permission states), `OfflineStrip`, `LoadingOverlay` |
| `indicators/` | `ItemPlate` (category plate with shimmer), `PriceText`, `NumText`, `CatalogueNumber`, `Avatar`, `StarRating`, `StatusLabel`, `TagLabel`, `StatusPath`, `AppProgressBar`, `ProgressRing`, `StepIndicator`, `Skeleton`, `GemBadge` |
| `inputs/` | `AppTextField`, `PasswordField`, `SearchPill`, `SelectField`, `AppChip` + `ChipScroller` / `ChipWrap`, `AppSwitch`, `AppRadio`, `AppCheckbox`, `PriceRangeSlider`, `OtpBoxes`, `NumericKeypad`, `FieldLabel` |
| `layout/` | `AppScaffold` (+ `SliverPad`), `ContentWidth` (caps the content width on tablets), `BottomActionBar`, `SectionHeader`, `AccentText`, `Pressable`, `NightSurface`, `MapPlaceholder` |
| `navigation/` | `AppTopBar` / `SliverAppTopBar`, `AppBackButton`, `DockNavigationBar`, `SegmentedTabs` |

Icons are `AppIcon(AppIcons.heart)` from `lib/core/icons/app_icons.dart`. Directional icons flip in Arabic.

## 9. Screens

Every designed screen and state is implemented and reachable. The numbered captures of the original (legacy) design can be regenerated with `flutter test test/screenshots/capture_screens_test.dart --dart-define=CAPTURE_SCREENSHOTS=true`, which writes `screenshots/light/`, `screenshots/dark/` and `screenshots/INDEX.md`.

| Feature | Screens (`lib/features/<feature>/presentation/screens/`) |
|---|---|
| onboarding | Welcome, Language choice, Registration, Email code, Preferences, Notification permission, Log in (+ error) |
| home | Home · For You (+ loading skeleton, offline, "Why these?" sheet), Categories, Collections (editorial, budget, nearby) |
| search | Search (recent, saved, browse), Results (grid or list, filters sheet, sort sheet, removable chips, save search, empty) |
| product | Product detail (active, reserved, sold, mine), Gallery, Seller profile, Offer sheet, Report sheet, Report sent |
| sell | Category, Form (clothing, phones, furniture, generic; duplicate photo), Upload (uploading, waiting offline, failed), Published |
| messages | Inbox, Conversation (negotiation, counteroffer sheet, reservation, meeting sheet, incoming offer, expired offer, blocked) |
| handover | Preparation, Show code, Scan, Enter code (+ invalid, locked), Camera denied, Waiting, Confirmed, Code expired, Review |
| saved | Favourites, Saved searches, Reserved (+ empty), Reservation detail (+ expired) |
| profile | Me dashboard (active, reserved, sold, drafts), Transactions |
| notifications | Notification centre (filters, unread, mark read, permission-off banner) |
| settings | Settings, Language, Notification settings (+ denied), Privacy, Blocked people |
| system | States index, Network error (also the router's fallback page) |

## 10. Dummy data

Used by the older tests and the screenshots only. The live app never shows it.

- **`lib/data/mock/`** holds the seed data: `mock_listings.dart` (the catalogue), `mock_users.dart` (people and avatars), `mock_conversations.dart` (threads and messages), `mock_activity.dart` (favourites, saved searches, reservations, drafts, transactions), `mock_notifications.dart`, `mock_reviews.dart`, `mock_curation.dart` (featured, collections) and `mock_reference.dart` (categories, wilayas, meeting places).
- **`lib/data/repositories/`** wraps it in in-memory stores that the controllers change: adding a listing, sending a message, blocking someone or marking a notification as read all update the UI at once. Restarting the app resets everything.
- User-facing text inside the data is a `LocalizedText(en, fr, ar)`. Read it with `context.loc(text)` in `build`, and with `context.stringsNow.of(text)` in callbacks (`loc` subscribes to the language and only works while building).
- The sample data agrees with itself, and `test/unit/stabilisation_test.dart` checks it: every ledger line points to a sold listing of the right person, every review about you comes from someone you exchanged with on that record, every reservation appears in its conversation, and every notification opens something that exists. Keep it that way when you add data.
- Dates and deadlines in the mock data (reservation holds, the agreed meeting) are relative to today, so countdowns always make sense. Code that shows a date or time reads `AppClock.now()` (`lib/core/utils/app_clock.dart`) instead of `DateTime.now()`, so tests can pin it.
- **Demo members.** `me` is Meriem A. (the signed-in user). **Thoraya Hamadache** (`u1`) and **Bouchra Allali** (`u2`) are full members, each with one account: a profile, listings (Thoraya `l01`, `l23`; Bouchra `l05`, `l29`), a conversation with you (`c1` counteroffer, `c2` reserved item with a meeting), reviews given and received, and (Bouchra) a completed handover in your ledger. Their name and photo come from `mock_users.dart` only, so they are the same on listings, chats, reviews, notifications and the seller page.
- Images: avatars and the log-in backgrounds are in `assets/images/`. Every member has their own profile photo (`test/widget/editorial_complete_journeys_test.dart` checks that none is shared). The profile photos are from [Unsplash](https://unsplash.com) under the Unsplash License (free to use, no attribution required). Product photos are drawn as category "plates" (`ItemPlate`), as in the design.

To add a listing, add a `Listing(...)` to `mock_listings.dart`. It shows up in search, categories and similar items automatically.

## 11. Navigation

- `lib/app/routes/route_names.dart` holds every path. Use `Routes.home` or `Routes.product('l01')` and never a raw string.
- `lib/app/routes/app_router.dart` is the go_router map. The five dock tabs (Home, Saved, Sell, Messages, Me) are a `StatefulShellRoute`, so each tab keeps its own stack and scroll position. `MainShell` draws the floating dock. Every other screen is pushed full screen above the dock.
- Use `context.push(...)` to open a screen with a back button and `context.go(...)` to switch to a tab or reset the stack. Query parameters select a tab, for example `/saved?tab=searches` or `/me?tab=drafts`.
- Bottom sheets and dialogs are not routes. Open them with the `show…Sheet` functions.
- Unknown paths show the network-error page with a way back. A product, conversation or reservation id that does not exist shows a "not available" page instead of another item.
- The search screen opened from the results bar (`Routes.searchFromResults`) goes back to the results instead of stacking a new results screen.

## 12. State management

**Listings from the backend use a Cubit** (`flutter_bloc`), as in the course architecture:

```
Home "Just listed" / sell flow
        ↓  BlocBuilder, context.read<ListingCubit>()
ListingCubit            lib/features/listings/logic/      states: ListingInitial, ListingLoading, ListingLoaded, ListingFailure
        ↓
ListingRepository       lib/data/repositories/            fetchListings(), publishListing(); merges backend listings into the shared catalogue
        ↓
ListingApiService       lib/data/remote/                  HTTP, JSON, timeouts → ApiException
        ↓  GET/POST /listings
FastAPI → PostgreSQL    iterra_backend/
```

`ListingCubit.publish` returns a `PublishResult` (`PublishSuccess` with the stored listing, or `PublishFailure` with the reason) and reloads the feed after a success. `SellController` keeps the photo-upload screens and hands the finished draft to the cubit.

The diagram ends in the same way for the other features: controller → repository → `IterraApi`. In the live app `SessionController`, `ConversationsController`, `HandoverController`, `ReviewController` and the activity controllers are replaced by their `Live…` subclasses, which ask the server instead of simulating the other person.

The rest of the app uses `provider` with `ChangeNotifier` controllers, wired once in `lib/app/app_dependencies.dart` through constructor injection and disposed with the app.

| Controller | Owns |
|---|---|
| `AppSettingsController` | language, theme, offline simulation, notification permission and channels, privacy, data saver |
| `SessionController` | registration, verification, log in (attempts, lockout), preferences |
| `HomeController` | loading skeleton, refresh, recently viewed |
| `ListingSearchController` | query, filters, sort, recent and saved searches |
| `FavoritesController` | favourites |
| `SellController` | the draft, photos, validation helpers, drafts, upload queue (progress, offline, failure, retry), publishing (through `ListingCubit.publish` in the app) |
| `ConversationsController` | inbox, messages, offers, counteroffers, reservations, meetings, blocking. The other person's replies are simulated after a short delay |
| `HandoverController` | who the other person is and whether I buy or sell, the record number, code countdown, keypad entry, attempts, lockout, completion (sold status, ledger line, note in the conversation) |
| `ReviewController`, `TransactionsController`, `NotificationsController` | reviews, ledger, notification centre |

Read state with `context.watch<T>()` or `context.select<T, R>(…)` in `build`, and call actions with `context.read<T>().action()` in callbacks. Short-lived UI state (a text field, a selected chip) stays in a `StatefulWidget`, which disposes its controllers.

## 13. How to add a new screen

1. Create `lib/features/<feature>/presentation/screens/my_screen.dart`:
   ```dart
   class MyScreen extends StatelessWidget {
     const MyScreen({super.key});

     @override
     Widget build(BuildContext context) {
       final s = context.strings;
       return AppScaffold(
         topSafeArea: false,
         slivers: [
           SliverAppTopBar(title: s.myTitle),
           SliverPad(child: Text(s.myBody, style: context.text.body)),
         ],
       );
     }
   }
   ```
2. Add the strings to `lib/core/l10n/strings/<feature>_strings.dart` in all three languages: `String get myTitle => t('Title', 'Titre', 'العنوان');`.
3. Add a path to `Routes` and a `GoRoute` in `app_router.dart`.
4. Link to it from an existing screen with `context.push(Routes.myScreen)`.
5. If it needs shared state, add a `ChangeNotifier` in the feature's `controllers/` and register it in `app_dependencies.dart`.
6. Add a `Shot(...)` to `test/screenshots/capture_screens_test.dart` so it is captured with the others.

## 14. How to add a new component

1. Put it in the matching folder of `lib/shared/widgets/` (or in the feature's `widgets/` if only one feature uses it).
2. Build it only from tokens: `context.colors`, `context.text`, `AppSpacing`, `AppRadius`, `AppDimensions`, `AppMotion.of(...)`. Add a token instead of writing a literal value.
3. Make it accessible: wrap tappable things in `Pressable` or give them `Semantics(button: true, label: …)`, keep targets at least 40 px, and do not rely on colour alone.
4. Make it direction-aware: use `EdgeInsetsDirectional`, `AlignmentDirectional` and `PositionedDirectional`.
5. Prefer `const` constructors and a short doc comment saying what it is for.

## 15. Testing and screenshots

```bash
flutter analyze
flutter test                       # unit and widget tests
```

Current results: [`../docs/TESTING.md`](../docs/TESTING.md).

| Folder | What it covers |
|---|---|
| `test/unit/` | formatters and validators, controllers, API service and error kinds, cold-start retry, listing Cubit, SQLite drafts, session persistence, photo upload pipeline, FCM foreground display, API URL override, app version |
| `test/widget/` | end-to-end journeys through the real screens (legacy and editorial designs): sign-in, Arabic RTL, dark mode, sell form and publishing, drafts across restarts, photos, backend feed states, editorial status-bar band, Arabic name order and mixed-direction text |
| `test/live/` | two complete apps side by side against the real backend code (`BACKEND_PYTHON`), and the older single-server check (`LIVE_API_URL`); **skipped** unless asked for |
| `test/screenshots/` | screenshot capture harness; **skipped** unless a capture flag is given (163 legacy captures with `CAPTURE_SCREENSHOTS=true`, 54 editorial captures with `CAPTURE_EDITORIAL=true`) |

The skipped tests are exactly these opt-in groups. They are skipped on purpose so that `flutter test` stays fast and never touches the network or overwrites images.

Widget tests use an in-memory backend (`test/fakes/`) and an in-memory SQLite database (`testDatabase()` in `test/helpers.dart`), so they never use the network. The end-to-end tests start their own server on a temporary database:

```bash
flutter test test/live --dart-define=BACKEND_PYTHON=<absolute path>/iterra_backend/.venv/bin/python
```

**Screenshots.** `screenshots/editorial/{light,dark}/` holds captures of the editorial design, rendered by Flutter's test engine from the real `IterraApp` at 390 × 844 logical px and 2× density (no phone status bar). To capture them again:

```bash
flutter test test/screenshots/capture_editorial_test.dart --dart-define=CAPTURE_EDITORIAL=true
```

## 16. Backend connection

Start the backend first (see `iterra_backend/README.md`):

```bash
cd iterra_backend
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

The app reads the server address from `API_BASE_URL` at build time (`lib/core/config/api_config.dart`). Nothing is hard-coded per machine, and no secret is stored in the app.

| Where the app runs | Command | Notes |
|---|---|---|
| Android emulator | `flutter run` | Default `http://10.0.2.2:8000`. `10.0.2.2` is the emulator's name for your computer. |
| Physical phone, same Wi-Fi | `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000` | Use your computer's LAN address (`ipconfig` on Windows, `ipconfig getifaddr en0` on macOS, `hostname -I` on Linux). The server must run with `--host 0.0.0.0`, and the firewall must allow port 8000. Check by opening `http://<that-address>:8000/health` in the phone's browser. |
| Deployed backend (Render) | `.\scripts\build_deployed_apk.ps1 -ApiBaseUrl https://YOUR-RENDER-SERVICE.onrender.com -Mode debug` (or `-Mode release`) | HTTPS only. The script refuses emulator, LAN, localhost, plain-http and placeholder addresses, checks Flutter 3.50.x / Dart 3.14.x, runs `flutter build apk --<mode> --dart-define=API_BASE_URL=…` and copies the APK to `build\deployed\Iterra_<mode>_<host>.apk`. Both modes are signed with the Android debug key. See `../DEPLOYMENT_GUIDE.md`. |

Android settings:
- `android/app/src/main/AndroidManifest.xml` has the `INTERNET` permission.
- Plain `http://` is allowed in **debug and profile** builds only (`android:usesCleartextTraffic="true"` in `src/debug` and `src/profile`), because the local server has no HTTPS. The release manifest does not set this flag. Checked on 12 Dec 2026: a release APK built with `--dart-define=API_BASE_URL=http://10.0.2.2:8001` still loaded `GET /listings` over plain HTTP on the emulator, because Dart's own HTTP client does not apply Android's cleartext setting. Do not rely on the manifest to block HTTP: a real release must point at an HTTPS server.

What the user sees:
- **Home → "Just listed"** shows the newest backend listings (up to 5): loading lines while the request runs, a message with **Try again** when the server cannot be reached, a short note when the database is empty. Pull to refresh reloads it. Tapping a listing opens the usual product page.
- Search and filters ask the server, so they cover the whole catalogue.
- **Sell → Add** opens the phone's gallery (Android Photo Picker, no permission needed); the chosen photos appear in the photo slots. **Publish** uploads each photo to `POST /uploads/images` (the backend stores it on Cloudinary), then sends the listing with `POST /listings` and the photos' secure URLs in `image_refs`. If anything fails, the upload screen shows its "failed" state with **Retry now**, and the draft and its photos are kept. See [18. Product photos](#18-product-photos).
- Listings with uploaded photos show them in cards, the product page and the gallery; the other listings keep their category plates.

- Every other action (chat, offers, reservations, handover, reviews, favourites, reports) is sent to the server first and shown when it answers. A message that could not be sent stays in the chat as "Not sent" and can be tapped to send it again.
- When the server ends the session, the app returns to the log-in page and says why.

Limits: [`../docs/REQUIREMENTS.md`](../docs/REQUIREMENTS.md).

## 17. Local database (drafts)

Listing drafts are stored on the phone in SQLite (`sqflite`), file `iterra.db` in the app's databases folder, so they survive closing the app and need no connection.

```
Sell form / Me → Drafts / Home "Finish your listing"
              ↓  (Provider, unchanged)
SellController   saveDraft · deleteDraft · resumeDraft · publish
   keeps the list in ActivityRepository.drafts (what the screens read)
   and writes every change through, in order:
              ↓
DraftLocalDataSource   lib/data/local/draft_local_data_source.dart
   getAll · getById · save (insert or update) · delete · count
              ↓
AppDatabase            lib/data/local/app_database.dart
   opens/creates iterra.db, schema version + migrations
```

- At start-up `AppDependencies` calls `SellController.loadSavedDrafts()`, which replaces the in-memory list with the saved drafts.
- Saving a resumed draft updates it in place (same id, same position). A new draft goes on top.
- When a listing cannot be published (offline, upload or server failure), the form is kept as an "upload failed" draft, the state the Me dashboard and Home's "Finish your listing" already show. Publishing it later removes it. Publishing to the backend is unchanged (`ListingCubit` → `ListingRepository` → `ListingApiService`).
- The live app starts with no draft, and removes the demo drafts an older version left. Demo mode seeds two.
- If the database cannot be opened, drafts keep working in memory and `SellController.draftStoreError` holds the error (logged with `debugPrint`).
- Schema changes: add an entry to `AppDatabase.migrations` and bump `AppDatabase.version`; never edit a shipped migration.
- Photos: since schema v2 a draft keeps its real photos (table `draft_photos`) and its publish key (`draft_publish_keys`). Drafts saved before v2 keep only their number of photos.
- To reset the database on the emulator, uninstall the app or clear its storage.

Table `drafts`: `id` TEXT PK · `title_en`, `title_fr`, `title_ar` TEXT · `category_id` TEXT · `photo_count` INTEGER (≥ 0) · `upload_failed` INTEGER 0/1 · `description` TEXT · `price` TEXT (digits as typed) · `item_condition` TEXT (enum name) · `open_to_offers` INTEGER 0/1 · `field_values` TEXT (JSON) · `chip_values` TEXT (JSON) · `created_at`, `updated_at` INTEGER (ms since epoch), index on `created_at`.

## 18. Product photos

```
PhotoStrip "Add" → SellController.pickPhotos → PhotoPicker (image_picker, 1600 px, JPEG q82)
                                             → PhotoFileStore: type from content, ≤ 5 MB, copy to <documents>/draft_photos/ph_….jpg
Save draft / offline / failure → SQLite draft_photos (path, uploaded URL) + draft_publish_keys
Publish → ImageUploadApi (POST /uploads/images, one photo at a time, photo id = Cloudinary public id)
        → URL saved with the draft after each photo
        → ListingCubit.publish (POST /listings, image_refs = URLs, Idempotency-Key = draft's publish key)
```

- Wiring: `PhotoServices.device()` in `AppDependencies`; tests pass fakes (`test/fakes/fake_photo_services.dart`). `IterraApp(simulatePhotos: true)` keeps the prototype's simulated photos (screenshots and the older journeys).
- Retry never repeats work: uploaded photos are skipped, a re-sent photo id returns the same Cloudinary image, and the publish key makes the backend return the first listing instead of a duplicate.
- Files are deleted only when no saved draft and not the open form refers to them (at start-up and after saving, deleting or publishing a draft), and never if the drafts could not be read.
- A photo whose file is gone (and was not uploaded yet) is marked **Missing** in its slot; Publish then asks to remove it and add it again.
- No Cloudinary credential is in the app: only the backend has them.

---

## 19. Editorial design (redesign) and switching designs

The app ships **two visual versions** of the same product. They share every model, repository, controller, Cubit, the local SQLite drafts, the FastAPI integration, localisation (EN/FR/AR, RTL) and the router. Only the presentation layer differs.

| | Original MVP (`AppDesign.legacy`) | Editorial redesign (`AppDesign.editorial`) |
|---|---|---|
| Screens | `lib/features/**/presentation/screens` | `lib/editorial/screens` |
| Shell / nav | `lib/app/routes/main_shell.dart` | `EdMainShell` / `EdFloatingNav` in `lib/editorial/widgets/ed_navigation.dart` |
| Tokens | `lib/app/theme/app_colors.dart` | `lib/editorial/design/ed_palette.dart`, `ed_theme.dart`, `ed_tokens.dart` |
| Type | Original fonts | Inter Tight (bundled, OFL) / IBM Plex Sans Arabic |

**How to switch**

- **At runtime:** Settings → **Design** (switch). The change is instant and keeps your place, tab and data.
- **At launch:** the app starts in the editorial design. To start in the original MVP: `flutter run --dart-define=ITERRA_DESIGN=legacy`.
- **In code:** `context.read<AppSettingsController>().setDesign(AppDesign.legacy)` (or `toggleDesign()`).
- **Tests** boot `IterraApp` with `design: AppDesign.legacy` by default, so the original journeys are unchanged; `test/widget/editorial_journeys_test.dart` and `test/widget/editorial_complete_journeys_test.dart` cover the redesign (every editorial page in light, dark and Arabic; chat text and photo; report flow; legal pages; language switch; share link; demo members).
- **Git:** the redesign was integrated on branch `feature/editorial-integration`; `main` keeps the pre-redesign release.

**How it is wired.** Every route in `app_router.dart` is wrapped in `Designed(legacy: …, editorial: …)` (`lib/editorial/designed.dart`), which reads `AppSettingsController.design`. Since the "Editorial complete" pass, **every** route has a full editorial page; none falls back to the re-themed MVP layout. The editorial pages call the same controllers as the MVP screens, so no business logic is duplicated:

| Area | Editorial file (`lib/editorial/screens/…`) | Controllers used |
|---|---|---|
| Log in, register, verify e-mail | `onboarding/ed_auth_screens.dart` | `SessionController` |
| Language, preferences, notification permission | `onboarding/ed_onboarding_steps.dart` | `AppSettingsController`, `SessionController` |
| Chat (offers, counteroffers, reservations, meetings, photos, blocked) | `messages/ed_conversation_screen.dart` | `ConversationsController` |
| Reservation detail | `saved/ed_reservation_screen.dart` | `ConversationsController`, `HandoverController` |
| Handover (prepare, show / scan / type code, waiting, success, expired) and review | `handover/ed_handover_screens.dart` | `HandoverController` |
| Transactions ledger, notifications | `profile/ed_account_screens.dart` | `ActivityController`, `NotificationsController` |
| Settings, language, notifications, privacy, blocked people, Terms, Privacy Policy | `settings/ed_settings_screens.dart` | `AppSettingsController`, `ReportsController`, `ConversationsController` |
| Collections | `discovery/ed_collection_screen.dart` | `ListingRepository` |
| Upload progress, published | `sell/ed_publish_screens.dart` | `SellController` |
| States index, network error, report sent | `system/ed_system_screens.dart` | `ReportsController` |

Shared page building blocks for these are in `lib/editorial/widgets/ed_page.dart` (`EdPage`, `EdRow`, `EdNotice`, `EdSpecTable`, `EdSteps`, `EdSectionLabel`, `EdActions`).

**Actions that used to be placeholders, now real in both designs**

- **Chat photos:** the attach button opens the gallery (`ConversationsController.pickAndSendPhoto`) and the photo appears in the thread; tap it to view full screen.
- **Share:** listing, collection, seller and "published" share buttons copy a link (`lib/core/utils/share_link.dart`) to the clipboard.
- **Reports:** reporting a listing, a person or a handover is recorded by `ReportsController` with a reference number (`RPT-2292`, …). The report-sent page shows it, and Settings → My reports lists every report with its status.
- **Terms of Service / Privacy Policy:** real pages at `/legal/terms` and `/legal/privacy`, linked from log-in, register and Settings.
- **Download my data:** Settings → Privacy writes a JSON copy of your profile, listings, favourites, ledger, reports and settings to the app's documents folder (`lib/core/utils/data_export.dart`), or copies it to the clipboard if the folder is not available.

**In the live app** QR scanning, "Forgot password" by e-mail and Google sign-in are not offered, because the camera reader, an e-mail provider and an OAuth client do not exist yet. Reports go to the server instead of `ReportsController`'s local list.

**Design-system components** (`lib/editorial/widgets`): `EdPhoto`, `EdOverlayTag`, `EdAccentText`, `EdLabel`, `EdLabelButton`, `EdIndexHeader`, `EdMegaLines`, `EdButton`, `EdCircleButton`, `EdBackButton`, `EdScaffold`, `EdTopBar`, `EdEntrance`, `EdBottomBar`, `EdChip`, `EdChipRow`, `EdEmptyState`, `EdRule`, `EdProductTile`, `EdHeart`, `EdProductRail`, `EdMosaic`, `EdTypeList`, `EdFan`, `EdLine`, `EdFloatingNav`.

**Photos.** `ListingPhotos` (`lib/core/utils/listing_photos.dart`) picks what the editorial screens show: a listing's uploaded Cloudinary photos first (resized by `CloudinaryUrls.display`), then, for demo listings `l01`–`l30`, the bundled photos in `assets/images/products/` (`lib/data/mock/mock_photos.dart`), otherwise a pastel category plate (also shown while a network photo loads or if it fails). The sell form keeps the real photo pipeline (gallery, phone copy, compression, upload with retry) through the shared `PhotoStrip` and `SellController`.

**Screenshots:** `flutter test test/screenshots/capture_editorial_test.dart --dart-define=CAPTURE_EDITORIAL=true` writes `screenshots/editorial/{light,dark}/`.

